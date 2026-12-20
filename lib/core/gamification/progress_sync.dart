import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/core/gamification/challenges.dart';
import 'package:masjid_app/core/gamification/history.dart';
import 'package:masjid_app/core/gamification/league_models.dart';
import 'package:masjid_app/core/network/api_client.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/api_providers.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';

/// Endpoint gamifikasi (Worker: backend/src/routes/progress.ts & league.ts).
class ProgressEndpoints {
  ProgressEndpoints._();
  static const progress = '/progress';
  static const league = '/league';
}

/// Kunci cache Liga terakhir (dipakai saat offline).
const kLeagueCache = 'hh_league_cache';

/// Hari yang dikirim di setiap sinkron (hari ini + 13 hari sebelumnya).
const int kSyncDays = 14;

bool get canSyncProgress {
  final t = PreferencesService.token;
  return PreferencesService.isLogin && t != null && t.isNotEmpty;
}

/// Senin pekan berjalan sebagai angka yyyymmdd (penanda ikut tantangan).
int challengeWeekStamp(DateTime now) =>
    int.parse(dayKey(GamificationHistory.weekStart(now)).replaceAll('-', ''));

/// Payload `PUT /progress` dari penyimpanan lokal.
Map<String, dynamic> buildProgressPayload(DateTime now) {
  final streakDay =
      PreferencesService.getString(DailyProgressNotifier.kStreakDay);
  return {
    'total_xp': PreferencesService.getInt(DailyProgressNotifier.kXp) ?? 0,
    'streak': PreferencesService.getInt(DailyProgressNotifier.kStreak) ?? 0,
    'streak_day': streakDay,
    'stats': {
      'khatam_done':
          PreferencesService.getInt(TilawahNotifier.kKhatamDone) ?? 0,
      'max_tier': PreferencesService.getInt(BadgeStats.kMaxTier) ?? 0,
      'longest_streak':
          PreferencesService.getInt(BadgeStats.kLongestStreak) ?? 0,
      // Tantangan yang diikuti pekan ini: ch_<id> = Senin (yyyymmdd).
      for (final id in Challenges.joined(now))
        'ch_$id': challengeWeekStamp(now),
    },
    'days': [
      for (final r in GamificationHistory.recent(now, kSyncDays))
        if (!r.isEmpty) r.toJson(),
    ],
  };
}

Set<String> _strs(Object? v) =>
    v is List ? v.map((e) => '$e').where((e) => e.isNotEmpty).toSet() : {};

int _int(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

/// Gabungkan progres dari server ke lokal (dipakai saat masuk / ganti HP):
/// XP total dan penghitung diambil yang terbesar, catatan harian digabung.
void mergeServerProgress(Map<String, dynamic> server, {DateTime? now}) {
  final localXp = PreferencesService.getInt(DailyProgressNotifier.kXp) ?? 0;
  final serverXp = _int(server['total_xp']);
  if (serverXp > localXp) {
    PreferencesService.setInt(DailyProgressNotifier.kXp, serverXp);
  }

  final localDay =
      PreferencesService.getString(DailyProgressNotifier.kStreakDay) ?? '';
  final localStreak =
      PreferencesService.getInt(DailyProgressNotifier.kStreak) ?? 0;
  final serverDay = '${server['streak_day'] ?? ''}';
  final serverStreak = _int(server['streak']);
  if (serverDay.isNotEmpty &&
      (serverDay.compareTo(localDay) > 0 ||
          (serverDay == localDay && serverStreak > localStreak))) {
    PreferencesService.setInt(DailyProgressNotifier.kStreak, serverStreak);
    PreferencesService.setString(DailyProgressNotifier.kStreakDay, serverDay);
  }

  final stats = server['stats'] is Map ? server['stats'] as Map : const {};
  void maxInt(String key, Object? v) {
    final n = _int(v);
    if (n > (PreferencesService.getInt(key) ?? 0)) {
      PreferencesService.setInt(key, n);
    }
  }

  maxInt(TilawahNotifier.kKhatamDone, stats['khatam_done']);
  maxInt(BadgeStats.kMaxTier, stats['max_tier']);
  maxInt(BadgeStats.kLongestStreak, stats['longest_streak']);
  maxInt(BadgeStats.kLongestStreak, server['longest_streak']);

  // Tantangan yang diikuti dari HP lain pada pekan ini.
  final at = now ?? DateTime.now();
  final week = challengeWeekStamp(at);
  for (final e in stats.entries) {
    final k = '${e.key}';
    if (k.startsWith('ch_') && _int(e.value) == week) {
      Challenges.join(k.substring(3), at);
    }
  }

  for (final d in (server['days'] as List? ?? const [])) {
    if (d is! Map) continue;
    final day = '${d['day'] ?? ''}';
    if (day.length != 10) continue;
    final local = GamificationHistory.read(day);
    final serverDayXp = _int(d['xp']);
    GamificationHistory.write(DayRecord(
      day: day,
      xp: serverDayXp > local.xp ? serverDayXp : local.xp,
      missions: {...local.missions, ..._strs(d['missions'])},
      prayers: {
        ...local.prayers,
        ..._strs(d['prayers']).map(int.tryParse).whereType<int>(),
      },
      acts: {...local.acts, ..._strs(d['acts'])},
    ));
  }
}

/// Catat tier Liga tertinggi (untuk lencana Liga Berlian).
void rememberTier(int tier) {
  if (tier > (PreferencesService.getInt(BadgeStats.kMaxTier) ?? 0)) {
    PreferencesService.setInt(BadgeStats.kMaxTier, tier);
  }
}

/// Sinkron progres lokal ke Worker: tarik sekali per sesi login, lalu kirim
/// keadaan lokal setiap ada perubahan (ditunda beberapa detik).
class ProgressSync {
  ProgressSync(this._ref, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Ref _ref;
  final DateTime Function() _clock;
  Timer? _timer;
  String? _pulledToken;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  ApiClient get _api => _ref.read(apiClientProvider);

  void schedule([Duration delay = const Duration(seconds: 3)]) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, syncNow);
  }

  /// Dipanggil saat progres lokal berubah.
  void onLocalChange() {
    if (_disposed) return;
    // Klaim XP tantangan yang baru selesai (di luar siklus build).
    scheduleMicrotask(() {
      if (_disposed) return;
      Challenges.claimCompleted(
          _clock(), _ref.read(dailyProgressProvider.notifier).addBonusXp);
    });
    schedule();
  }

  Future<void> syncNow() async {
    if (_disposed || !canSyncProgress) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      final token = PreferencesService.token;
      if (_pulledToken != token) {
        await _pull();
        _pulledToken = token;
      }
      await _push();
    } catch (e) {
      debugPrint('ProgressSync gagal: $e');
    } finally {
      _running = false;
      if (_again) {
        _again = false;
        schedule();
      }
    }
  }

  Future<void> _pull() async {
    final res = await _api.get<Map<String, dynamic>>(ProgressEndpoints.progress,
        fromJson: (j) => Map<String, dynamic>.from(j as Map));
    final data = res.data;
    if (!res.success || data == null) return;
    mergeServerProgress(data, now: _clock());
    final league = data['league'];
    if (league is Map) rememberTier(_int(league['tier']));
    if (_disposed) return;
    _ref.read(dailyProgressProvider.notifier).refresh();
    _ref.read(tilawahProvider.notifier).refresh();
  }

  Future<void> _push() async {
    final res = await _api.put<Map<String, dynamic>>(ProgressEndpoints.progress,
        data: buildProgressPayload(_clock()),
        fromJson: (j) => Map<String, dynamic>.from(j as Map));
    final league = res.data?['league'];
    if (league is Map) rememberTier(_int(league['tier']));
    if (!_disposed) _ref.invalidate(leagueProvider);
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}

final progressSyncProvider = Provider<ProgressSync>((ref) {
  final sync = ProgressSync(ref);
  ref.listen(dailyProgressProvider, (_, __) => sync.onLocalChange());
  ref.listen(
      tilawahProvider.select((t) => t.khatamDone), (_, __) => sync.schedule());
  ref.listen(authNotifierProvider, (prev, next) {
    if (next.valueOrNull != null) sync.schedule(Duration.zero);
  });
  ref.onDispose(sync.dispose);
  sync.schedule(const Duration(seconds: 1));
  return sync;
});

/// Liga pekan ini. `null` bila belum masuk dengan akun email.
/// Saat offline memakai hasil terakhir yang tersimpan.
final leagueProvider = FutureProvider<LeagueInfo?>((ref) async {
  ref.watch(authNotifierProvider.select((a) => a.valueOrNull?.id));
  if (!canSyncProgress) {
    PreferencesService.remove(kLeagueCache);
    return null;
  }
  try {
    final res = await ref.read(apiClientProvider).get<Map<String, dynamic>>(
        ProgressEndpoints.league,
        fromJson: (j) => Map<String, dynamic>.from(j as Map));
    final data = res.data;
    if (!res.success || data == null) throw StateError(res.message);
    final info = LeagueInfo.fromJson(data);
    rememberTier(info.tier);
    PreferencesService.setString(kLeagueCache, jsonEncode(info.toJson()));
    return info;
  } catch (e) {
    final cached = PreferencesService.getString(kLeagueCache);
    if (cached != null) {
      try {
        return LeagueInfo.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached) as Map));
      } catch (_) {}
    }
    rethrow;
  }
});

/// Peserta tantangan pekan ini (`GET /progress/challenge/:id`).
class ChallengeParticipants {
  const ChallengeParticipants(this.count, this.names);
  final int count;
  final List<String> names;
}

final challengeParticipantsProvider = FutureProvider.autoDispose
    .family<ChallengeParticipants?, String>((ref, id) async {
  if (!canSyncProgress) return null;
  final res = await ref.read(apiClientProvider).get<Map<String, dynamic>>(
      '${ProgressEndpoints.progress}/challenge/$id',
      fromJson: (j) => Map<String, dynamic>.from(j as Map));
  final data = res.data;
  if (!res.success || data == null) return null;
  return ChallengeParticipants(_int(data['count']), [
    for (final p in (data['participants'] as List? ?? const []))
      if (p is Map) '${p['name'] ?? ''}',
  ]);
});
