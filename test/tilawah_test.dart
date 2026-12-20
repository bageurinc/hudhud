import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Mushaf', () {
    test('halaman dan juz ayat', () {
      expect(Mushaf.pageOf(1, 1), 1);
      expect(Mushaf.pageOf(2, 1), 2);
      expect(Mushaf.pageOf(18, 24), 296);
      expect(Mushaf.pageOf(114, 6), 604);
      expect(Mushaf.juzOf(18, 24), 15);
      expect(Mushaf.juzOf(18, 75), 16);
      expect(Mushaf.verseCount(18), 110);
    });

    test('segmen halaman menutup seluruh 6236 ayat tanpa celah', () {
      var total = 0;
      for (var p = 1; p <= Mushaf.totalPages; p++) {
        for (final s in Mushaf.segments(p)) {
          expect(Mushaf.pageOf(s.surah, s.from), p);
          expect(Mushaf.pageOf(s.surah, s.to), p);
          total += s.to - s.from + 1;
        }
      }
      expect(total, 6236);
      expect(Mushaf.segments(604).map((s) => s.surah), [112, 113, 114]);
    });
  });

  group('TilawahNotifier', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PreferencesService.init();
    });

    test('target harian, XP sekali, progres surah, dan bookmark', () {
      final now = DateTime(2026, 12, 18, 9);
      var xp = 0;
      var firstPage = 0;
      final n = TilawahNotifier(
          clock: () => now,
          onXp: (v) => xp += v,
          onFirstPage: () => firstPage++);
      expect(n.state.target, kDefaultTilawahTarget);

      final first = n.markPage(1);
      expect(first.alreadyRead, isFalse);
      expect(firstPage, 1);
      expect(n.state.isSurahDone(1), isTrue);

      expect(n.markPage(1).alreadyRead, isTrue);
      expect(n.state.pagesReadToday, 1);

      for (final p in [2, 3, 4]) {
        expect(n.markPage(p).targetJustReached, isFalse);
      }
      final done = n.markPage(5);
      expect(done.targetJustReached, isTrue);
      expect(xp, kTilawahTargetXp);
      expect(n.markPage(6).targetJustReached, isFalse);
      expect(xp, kTilawahTargetXp);
      expect(firstPage, 1);
      expect(n.state.surahFraction(2), greaterThan(0));
      expect(n.state.khatamFraction, 6 / 604);

      expect(n.toggleBookmark(18, 24), isTrue);
      expect(n.state.isBookmarked(18, 24), isTrue);
      expect(n.toggleBookmark(18, 24), isFalse);

      // Tersimpan.
      final reloaded = TilawahNotifier(clock: () => now);
      expect(reloaded.state.pagesReadToday, 6);
      expect(reloaded.state.rewardedToday, isTrue);
    });

    test('lencana 7 hari tilawah', () {
      var now = DateTime(2026, 12, 1, 9);
      final n = TilawahNotifier(clock: () => now);
      for (var d = 0; d < 6; d++) {
        expect(n.markPage(10 + d).newBadges, isEmpty);
        now = now.add(const Duration(days: 1));
      }
      expect(n.markPage(20).newBadges, {QuranBadge.tilawah7});
      expect(n.state.dayStreak, 7);
    });
  });
}
