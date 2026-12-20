import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/doa_harian_data.dart';
import 'package:masjid_app/pages/dzikir/dzikir_sesi_page.dart';
import 'package:masjid_app/pages/ibadah/ibadah_page.dart';
import 'package:masjid_app/pages/tasbih/tasbih_store.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 18, 13, 48);
  String day(int back) => dayKey(now.subtract(Duration(days: back)));

  Future<void> prefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    await PreferencesService.init();
  }

  group('prayerStreak', () {
    test('menghitung hari lengkap berturut-turut sampai kemarin', () async {
      await prefs({
        for (var b = 1; b <= 5; b++) 'hh_prayers_${day(b)}': '1,2,3,4,5',
        'hh_prayers_${day(6)}': '1,2,3',
      });
      expect(prayerStreak(now, todayDone: {1, 2}), 5);
      expect(prayerStreak(now, todayDone: {1, 2, 3, 4, 5}), 6);
    });

    test('nol bila kemarin tidak lengkap', () async {
      await prefs({'hh_prayers_${day(1)}': '1,2,3,4'});
      expect(prayerStreak(now, todayDone: {}), 0);
    });
  });

  group('DailyProgressNotifier', () {
    test('unmarkPrayer mengembalikan XP', () async {
      await prefs({'hh_total_xp': 100});
      final n = DailyProgressNotifier(clock: () => now);
      n.markPrayer(3);
      expect(n.state.totalXp, 100 + kPrayerXp);
      n.unmarkPrayer(3);
      expect(n.state.prayersDone, isEmpty);
      expect(n.state.totalXp, 100);
    });

    test('rewardOnce hanya sekali per hari', () async {
      await prefs({'hh_total_xp': 0});
      final n = DailyProgressNotifier(clock: () => now);
      expect(n.rewardOnce('tasbih', 10), isTrue);
      expect(n.rewardOnce('tasbih', 10), isFalse);
      expect(n.state.totalXp, 10);
      expect(n.rewarded('tasbih'), isTrue);
    });

    test('completeMission tidak membatalkan misi yang sudah selesai', () async {
      await prefs({});
      final n = DailyProgressNotifier(clock: () => now);
      n.completeMission('dzikir_petang');
      n.completeMission('dzikir_petang');
      expect(n.state.isMissionDone('dzikir_petang'), isTrue);
      expect(n.state.totalXp, 10);
    });
  });

  group('TasbihStore', () {
    test('simpan dan muat ulang di hari yang sama', () async {
      await prefs({});
      TasbihStore.save(
          const TasbihSnapshot(phrase: 2, count: 12, rounds: 1, target: 99),
          now);
      final s = TasbihStore.load(now);
      expect((s.phrase, s.count, s.rounds, s.target), (2, 12, 1, 99));
    });

    test('hitungan direset di hari berikutnya, target tetap', () async {
      await prefs({});
      TasbihStore.save(
          const TasbihSnapshot(count: 12, rounds: 3, target: 99), now);
      final s = TasbihStore.load(now.add(const Duration(days: 1)));
      expect((s.count, s.rounds, s.target), (0, 0, 99));
    });

    test('total harian bertambah', () async {
      await prefs({});
      TasbihStore.addToday(5, now);
      TasbihStore.addToday(3, now);
      expect(TasbihStore.totalOn(now), 8);
    });
  });

  group('Doa harian', () {
    test('id unik dan doa pilihan berganti tiap hari', () {
      final ids = DoaHarianData.all.map((d) => d.id).toSet();
      expect(ids.length, DoaHarianData.all.length);
      expect(DoaHarianData.featured(DateTime(2026, 12, 18)).id,
          isNot(DoaHarianData.featured(DateTime(2026, 12, 19)).id));
    });

    test('hafalCount hanya menghitung yang tuntas', () {
      expect(DoaHafalanStore.hafalCount({'a': 3, 'b': 2, 'c': 1}), 1);
    });
  });

  group('Pengaturan adzan', () {
    test('mode mengikuti toggle dan suara per waktu', () {
      const s = AppSettings(
        adzanPrayers: {'subuh': true, 'ashar': true, 'isya': false},
        adzanSounds: {'ashar': 'bunyi'},
      );
      expect(s.modeOf('subuh'), AdzanMode.adzan);
      expect(s.modeOf('ashar'), AdzanMode.bunyi);
      expect(s.modeOf('isya'), AdzanMode.senyap);
    });

    test('setMode menyimpan senyap sebagai sholat mati', () async {
      await prefs({});
      final n = AppSettingsNotifier();
      await n.setMode('dzuhur', AdzanMode.senyap);
      expect(n.state.modeOf('dzuhur'), AdzanMode.senyap);
      await n.setMode('dzuhur', AdzanMode.bunyi);
      expect(n.state.modeOf('dzuhur'), AdzanMode.bunyi);
      expect(AppSettingsNotifier().state.modeOf('dzuhur'), AdzanMode.bunyi);
    });
  });

  group('Format', () {
    test('label tanggal & sisa waktu', () {
      expect(ibadahDateLabel(DateTime(2026, 12, 18)),
          startsWith('Jumat, 18 Des 2026 • '));
      expect(
          shortRemaining(const Duration(hours: 1, minutes: 24)), '1j 24m lagi');
      expect(shortRemaining(const Duration(minutes: 5)), '5m lagi');
      expect(zoneLabel('Asia/Jakarta'), 'WIB (UTC+7)');
      expect(zoneLabel('Asia/Makassar'), 'WITA (UTC+8)');
    });

    test('dzikir default pagi/petang', () {
      expect(DzikirSesiPage.defaultWaktu(DateTime(2026, 1, 1, 6)), 'pagi');
      expect(DzikirSesiPage.defaultWaktu(DateTime(2026, 1, 1, 16)), 'petang');
    });
  });
}
