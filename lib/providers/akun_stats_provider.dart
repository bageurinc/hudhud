import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// XP hadiah `rewardOnce` per awalan kunci (lihat halaman tasbih, doa
/// harian, dan cari masjid).
const _rewardXp = <String, int>{'tasbih': 10, 'doa_': 5, 'checkin_': 15};

int _rewardXpFor(String key) {
  for (final e in _rewardXp.entries) {
    if (key == e.key || (e.key.endsWith('_') && key.startsWith(e.key))) {
      return e.value;
    }
  }
  return 0;
}

/// XP yang diperoleh pada tanggal [day], dihitung ulang dari riwayat lokal:
/// misi harian, sholat yang ditandai, bonus target tilawah, dan hadiah harian.
int xpOn(DateTime day, {Iterable<String>? keys}) {
  final d = dayKey(day);
  // XP harian yang tercatat langsung (termasuk bonus tantangan dan hasil
  // sinkron dari server) lebih akurat daripada hitung ulang.
  final recorded = PreferencesService.getInt(DailyProgressNotifier.kDayXp(d));
  if (recorded != null) return recorded;
  var xp = 0;
  final missions = (PreferencesService.getString('hh_missions_$d') ?? '')
      .split(',')
      .where((e) => e.isNotEmpty)
      .toSet();
  for (final m in DailyMission.all) {
    if (missions.contains(m.id)) xp += m.xp;
  }
  xp += prayersDoneOn(day).length * kPrayerXp;
  if (PreferencesService.getBool('hh_tilawah_reward_$d') ?? false) {
    xp += kTilawahTargetXp;
  }
  final suffix = '_$d';
  for (final k in keys ?? PreferencesService.keys) {
    if (!k.startsWith('hh_reward_') || !k.endsWith(suffix)) continue;
    if (!(PreferencesService.getBool(k) ?? false)) continue;
    xp += _rewardXpFor(k.substring(10, k.length - suffix.length));
  }
  return xp;
}

/// Liga berdasarkan total XP (sementara, sampai papan peringkat Liga
/// tersinkron dengan server).
String ligaName(int totalXp) {
  if (totalXp >= 5000) return i18n('lainnya.liga_berlian');
  if (totalXp >= 2000) return i18n('lainnya.liga_emas');
  if (totalXp >= 500) return i18n('lainnya.liga_perak');
  return i18n('lainnya.liga_perunggu');
}

class AkunStats {
  const AkunStats({
    required this.weekXp,
    required this.todayIndex,
    required this.prayerPercent,
  });

  /// XP Senin…Minggu pekan ini.
  final List<int> weekXp;

  /// Indeks hari ini di [weekXp] (0 = Senin).
  final int todayIndex;

  /// Persentase sholat wajib yang ditandai selama 7 hari terakhir.
  final int prayerPercent;

  int get weekTotal => weekXp.fold(0, (a, b) => a + b);
}

AkunStats computeAkunStats(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final keys = PreferencesService.keys;
  final week = [
    for (var i = 0; i < 7; i++)
      i < today.weekday ? xpOn(monday.add(Duration(days: i)), keys: keys) : 0
  ];
  var prayers = 0;
  for (var b = 0; b < 7; b++) {
    prayers += prayersDoneOn(today.subtract(Duration(days: b)))
        .where((id) => id >= 1 && id <= 5)
        .length;
  }
  return AkunStats(
    weekXp: week,
    todayIndex: today.weekday - 1,
    prayerPercent: (prayers * 100 / 35).round(),
  );
}

/// Jam yang dipakai statistik Akun (diganti di tes/screenshot).
final akunClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Statistik tab Akun; dihitung ulang saat progres harian/tilawah berubah.
final akunStatsProvider = Provider<AkunStats>((ref) {
  ref.watch(dailyProgressProvider);
  ref.watch(tilawahProvider);
  return computeAkunStats(ref.watch(akunClockProvider)());
});

/// Bulan pertama aplikasi dipakai di perangkat ini (untuk "Bergabung ...").
DateTime joinedAt(DateTime now) {
  const k = 'hh_joined_at';
  final saved = DateTime.tryParse(PreferencesService.getString(k) ?? '');
  if (saved != null) return saved;
  PreferencesService.setString(k, dayKey(now));
  return now;
}
