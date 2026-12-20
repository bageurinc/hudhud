import 'package:masjid_app/core/quran/mushaf_data.dart';
import 'package:masjid_app/models/quran_models.dart';

/// Rentang ayat satu surah di satu halaman mushaf.
class PageSegment {
  const PageSegment(this.surah, this.from, this.to);
  final int surah;
  final int from;
  final int to;

  @override
  bool operator ==(Object other) =>
      other is PageSegment &&
      other.surah == surah &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(surah, from, to);

  @override
  String toString() => 'PageSegment($surah:$from-$to)';
}

/// Pembagian halaman mushaf standar Madinah (604 halaman).
class Mushaf {
  Mushaf._();

  static const int totalPages = 604;
  static const int totalSurah = 114;

  static int verseCount(int surah) =>
      (surah < 1 || surah > totalSurah) ? 0 : kSurahVerseCounts[surah - 1];

  static int _key(int surah, int ayat) => surah * 1000 + ayat;

  static int _startKey(int page) =>
      _key(kMushafPageStarts[(page - 1) * 2], kMushafPageStarts[(page - 1) * 2 + 1]);

  /// Nomor halaman (1..604) tempat ayat berada.
  static int pageOf(int surah, int ayat) {
    final k = _key(surah.clamp(1, totalSurah),
        ayat.clamp(1, verseCount(surah.clamp(1, totalSurah))));
    var lo = 1, hi = totalPages;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_startKey(mid) <= k) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Ayat-ayat di halaman [page], per surah.
  static List<PageSegment> segments(int page) {
    final p = page.clamp(1, totalPages);
    var surah = kMushafPageStarts[(p - 1) * 2];
    var ayat = kMushafPageStarts[(p - 1) * 2 + 1];
    final endKey = p == totalPages ? _key(totalSurah + 1, 0) : _startKey(p + 1);
    final out = <PageSegment>[];
    while (_key(surah, ayat) < endKey && surah <= totalSurah) {
      final last = verseCount(surah);
      final nextKeySameSurah = endKey ~/ 1000 == surah ? endKey % 1000 - 1 : last;
      final to = nextKeySameSurah.clamp(ayat, last);
      out.add(PageSegment(surah, ayat, to));
      surah++;
      ayat = 1;
    }
    return out;
  }

  /// Halaman-halaman yang memuat surah [surah].
  static List<int> pagesOfSurah(int surah) {
    final first = pageOf(surah, 1);
    final last = pageOf(surah, verseCount(surah));
    return [for (var p = first; p <= last; p++) p];
  }

  /// Nomor juz untuk ayat, dari tabel awal juz.
  static int juzOf(int surah, int ayat) {
    for (var i = kQuranJuzList.length - 1; i >= 0; i--) {
      final j = kQuranJuzList[i];
      if (surah > j.startSurahNumber ||
          (surah == j.startSurahNumber && ayat >= j.startAyat)) {
        return j.juzNumber;
      }
    }
    return 1;
  }
}
