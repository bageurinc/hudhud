import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';

/// Misi harian di kartu "Target Harian" Beranda.
class DailyMission {
  const DailyMission(this.id, this.label, this.xp);
  final String id;
  final String label;
  final int xp;

  static const all = <DailyMission>[
    DailyMission('quran', "Baca 1 halaman Qur'an", 20),
    DailyMission('dzikir_pagi', 'Dzikir pagi', 10),
    DailyMission('doa_makan', 'Doa sebelum makan', 5),
    DailyMission('hadits', 'Baca 1 hadits', 10),
    DailyMission('dzikir_petang', 'Dzikir petang', 10),
  ];
}

/// XP untuk setiap sholat wajib yang ditandai.
const int kPrayerXp = 10;

/// Progres gamifikasi harian yang disimpan lokal (per tanggal).
class DailyProgress {
  const DailyProgress({
    required this.date,
    required this.missionsDone,
    required this.prayersDone,
    required this.totalXp,
    required this.streak,
    required this.dailyTarget,
  });

  final String date;
  final Set<String> missionsDone;

  /// Id sholat (1 Subuh … 5 Isya, sesuai `JadwalShalatModel.toItems`).
  final Set<int> prayersDone;
  final int totalXp;
  final int streak;
  final int dailyTarget;

  /// Nyawa belum punya mekanik; tetap penuh.
  int get hearts => 5;
  int get gems => totalXp;
  int get level => 1 + totalXp ~/ 100;

  int get amalanDone => missionsDone.length + prayersDone.length;
  int get amalanRemaining =>
      (dailyTarget - amalanDone).clamp(0, dailyTarget).toInt();

  bool isMissionDone(String id) => missionsDone.contains(id);
  bool isPrayerDone(int id) => prayersDone.contains(id);
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DailyProgressNotifier extends StateNotifier<DailyProgress> {
  DailyProgressNotifier({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(_load((clock ?? DateTime.now)()));

  final DateTime Function() _clock;

  static const _kXp = 'hh_total_xp';
  static const _kStreak = 'hh_streak_count';
  static const _kStreakDay = 'hh_streak_day';
  static String _kMissions(String day) => 'hh_missions_$day';
  static String _kPrayers(String day) => 'hh_prayers_$day';

  static Set<String> _readSet(String key) {
    final raw = PreferencesService.getString(key) ?? '';
    return raw.split(',').where((e) => e.isNotEmpty).toSet();
  }

  static DailyProgress _load(DateTime now) {
    final today = dayKey(now);
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));
    final streakDay = PreferencesService.getString(_kStreakDay);
    final storedStreak = PreferencesService.getInt(_kStreak) ?? 0;
    final streak =
        (streakDay == today || streakDay == yesterday) ? storedStreak : 0;
    return DailyProgress(
      date: today,
      missionsDone: _readSet(_kMissions(today)),
      prayersDone:
          _readSet(_kPrayers(today)).map(int.tryParse).whereType<int>().toSet(),
      totalXp: PreferencesService.getInt(_kXp) ?? 0,
      streak: streak,
      dailyTarget: PreferencesService.dailyTarget,
    );
  }

  /// Muat ulang bila tanggal berganti atau target diubah.
  void refresh() => state = _load(_clock());

  void _ensureToday() {
    if (state.date != dayKey(_clock())) refresh();
  }

  void _addXp(int delta) {
    final xp = (state.totalXp + delta).clamp(0, 1 << 30).toInt();
    PreferencesService.setInt(_kXp, xp);
    var streak = state.streak;
    if (delta > 0) {
      final now = _clock();
      final today = dayKey(now);
      final last = PreferencesService.getString(_kStreakDay);
      if (last != today) {
        final yesterday = dayKey(now.subtract(const Duration(days: 1)));
        streak = last == yesterday ? streak + 1 : 1;
        PreferencesService.setInt(_kStreak, streak);
        PreferencesService.setString(_kStreakDay, today);
      }
    }
    state = DailyProgress(
      date: state.date,
      missionsDone: state.missionsDone,
      prayersDone: state.prayersDone,
      totalXp: xp,
      streak: streak,
      dailyTarget: state.dailyTarget,
    );
  }

  void toggleMission(DailyMission mission) {
    _ensureToday();
    final done = {...state.missionsDone};
    final wasDone = !done.add(mission.id);
    if (wasDone) done.remove(mission.id);
    PreferencesService.setString(_kMissions(state.date), done.join(','));
    state = DailyProgress(
      date: state.date,
      missionsDone: done,
      prayersDone: state.prayersDone,
      totalXp: state.totalXp,
      streak: state.streak,
      dailyTarget: state.dailyTarget,
    );
    _addXp(wasDone ? -mission.xp : mission.xp);
  }

  /// Batalkan tanda sholat hari ini (XP ikut dikurangi).
  void unmarkPrayer(int prayerId) {
    _ensureToday();
    if (!state.prayersDone.contains(prayerId)) return;
    final done = {...state.prayersDone}..remove(prayerId);
    PreferencesService.setString(_kPrayers(state.date), done.join(','));
    state = DailyProgress(
      date: state.date,
      missionsDone: state.missionsDone,
      prayersDone: done,
      totalXp: state.totalXp,
      streak: state.streak,
      dailyTarget: state.dailyTarget,
    );
    _addXp(-kPrayerXp);
  }

  /// Tandai misi selesai (tidak membatalkan bila sudah selesai).
  void completeMission(String missionId) {
    _ensureToday();
    if (state.missionsDone.contains(missionId)) return;
    final mission = DailyMission.all.where((m) => m.id == missionId);
    if (mission.isEmpty) return;
    toggleMission(mission.first);
  }

  /// XP tambahan (mis. target tilawah tercapai).
  void addBonusXp(int xp) {
    _ensureToday();
    if (xp > 0) _addXp(xp);
  }

  /// Beri XP sekali per hari untuk [key] (mis. tasbih, check-in masjid).
  /// Mengembalikan `false` bila hadiah hari ini sudah diambil.
  bool rewardOnce(String key, int xp) {
    _ensureToday();
    final k = 'hh_reward_${key}_${state.date}';
    if (PreferencesService.getBool(k) ?? false) return false;
    PreferencesService.setBool(k, true);
    _addXp(xp);
    return true;
  }

  /// Apakah hadiah [key] hari ini sudah diambil.
  bool rewarded(String key) =>
      PreferencesService.getBool('hh_reward_${key}_${dayKey(_clock())}') ??
      false;

  void markPrayer(int prayerId) {
    _ensureToday();
    if (state.prayersDone.contains(prayerId)) return;
    final done = {...state.prayersDone, prayerId};
    PreferencesService.setString(_kPrayers(state.date), done.join(','));
    state = DailyProgress(
      date: state.date,
      missionsDone: state.missionsDone,
      prayersDone: done,
      totalXp: state.totalXp,
      streak: state.streak,
      dailyTarget: state.dailyTarget,
    );
    _addXp(kPrayerXp);
  }
}

final dailyProgressProvider =
    StateNotifierProvider<DailyProgressNotifier, DailyProgress>(
        (ref) => DailyProgressNotifier());

/// Sholat wajib yang ditandai pada tanggal [day] (riwayat lokal).
Set<int> prayersDoneOn(DateTime day) {
  final raw = PreferencesService.getString('hh_prayers_${dayKey(day)}') ?? '';
  return raw.split(',').map(int.tryParse).whereType<int>().toSet();
}

/// Hari beruntun dengan 5 sholat wajib lengkap, berakhir hari ini (atau
/// kemarin bila hari ini belum lengkap).
int prayerStreak(DateTime today, {Set<int>? todayDone}) {
  bool full(DateTime d, int offset) =>
      (offset == 0 && todayDone != null ? todayDone : prayersDoneOn(d))
          .containsAll(const {1, 2, 3, 4, 5});
  var offset = full(today, 0) ? 0 : 1;
  var count = 0;
  while (count < 366) {
    final d = today.subtract(Duration(days: offset));
    if (!full(d, offset)) break;
    count++;
    offset++;
  }
  return count;
}
