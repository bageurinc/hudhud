import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/akun_stats_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Jumat, 18 Des 2026.
  final now = DateTime(2026, 12, 18, 9);
  String day(int back) => dayKey(now.subtract(Duration(days: back)));

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'hh_prayers_${day(0)}': '1,2,3',
      'hh_missions_${day(0)}': 'quran,hadits',
      'hh_tilawah_reward_${day(0)}': true,
      'hh_reward_tasbih_${day(0)}': true,
      'hh_reward_doa_makan_${day(0)}': true,
      'hh_reward_checkin_42_${day(0)}': true,
      'hh_prayers_${day(1)}': '1,2,3,4,5',
      // Pekan lalu: tidak masuk grafik.
      'hh_prayers_${day(7)}': '1,2,3,4,5',
    });
    await PreferencesService.init();
  });

  test('XP harian dihitung dari misi, sholat, tilawah, dan hadiah', () {
    // 3 sholat (30) + quran 20 + hadits 10 + tilawah 20 + tasbih 10
    // + doa 5 + check-in 15
    expect(xpOn(now), 110);
    expect(xpOn(now.subtract(const Duration(days: 1))), 50);
    expect(xpOn(now.subtract(const Duration(days: 2))), 0);
  });

  test('grafik pekan Senin–Minggu dan persen sholat 7 hari', () {
    final s = computeAkunStats(now);
    expect(s.todayIndex, 4);
    expect(s.weekXp, [0, 0, 0, 50, 110, 0, 0]);
    expect(s.weekTotal, 160);
    // 8 dari 35 sholat (hari ke-7 lalu di luar jendela 7 hari)
    expect(s.prayerPercent, 23);
  });

  test('nama liga mengikuti total XP', () {
    expect(ligaName(0), 'Liga Perunggu');
    expect(ligaName(600), 'Liga Perak');
    expect(ligaName(2500), 'Liga Emas');
    expect(ligaName(9000), 'Liga Berlian');
  });
}
