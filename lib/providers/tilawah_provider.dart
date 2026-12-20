import 'package:masjid_app/core/i18n/i18n.dart';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// XP saat target halaman harian tercapai.
const int kTilawahTargetXp = 20;

/// Target halaman harian bawaan.
const int kDefaultTilawahTarget = 5;

/// Lencana di strip "Pencapaian Qur'an".
enum QuranBadge {
  tilawah7('7 Hari Tilawah'),
  juz30('Juz 30 Selesai'),
  hafalMulk('Hafal Al-Mulk');

  const QuranBadge(this.label);
  final String label;

  /// Nama lencana dalam bahasa aktif.
  String get title => tOr('lainnya.quran_badge.$name', label);
}

/// Progres tilawah lokal: halaman hari ini, putaran khatam, progres per
/// surah, hari-hari tilawah, dan ayat yang ditandai (bookmark).
class TilawahState {
  const TilawahState({
    required this.date,
    required this.pagesToday,
    required this.target,
    required this.khatamDone,
    required this.cyclePages,
    required this.surahMax,
    required this.days,
    required this.bookmarks,
    required this.rewardedToday,
  });

  final String date;
  final Set<int> pagesToday;
  final int target;

  /// Jumlah khatam yang sudah selesai.
  final int khatamDone;

  /// Halaman yang sudah dibaca pada putaran khatam berjalan.
  final Set<int> cyclePages;

  /// Ayat tertinggi yang sudah dibaca per surah.
  final Map<int, int> surahMax;

  /// Tanggal (yyyy-mm-dd) yang ada tilawahnya.
  final Set<String> days;

  /// Ayat yang ditandai, format `surah:ayat`, terbaru di akhir.
  final List<String> bookmarks;
  final bool rewardedToday;

  int get pagesReadToday => pagesToday.length;
  int get remaining => (target - pagesReadToday).clamp(0, target).toInt();
  bool get targetReached => pagesReadToday >= target;
  double get targetFraction =>
      target <= 0 ? 0 : (pagesReadToday / target).clamp(0, 1).toDouble();

  /// Khatam ke-berapa yang sedang berjalan.
  int get khatamRound => khatamDone + 1;
  double get khatamFraction => cyclePages.length / Mushaf.totalPages;

  double surahFraction(int surah) {
    final total = Mushaf.verseCount(surah);
    if (total == 0) return 0;
    return ((surahMax[surah] ?? 0) / total).clamp(0, 1).toDouble();
  }

  bool isSurahDone(int surah) => surahFraction(surah) >= 1;

  bool isBookmarked(int surah, int ayat) => bookmarks.contains('$surah:$ayat');

  /// Hari tilawah beruntun sampai hari ini (atau kemarin).
  int get dayStreak {
    final today = DateTime.parse(date);
    var d =
        days.contains(date) ? today : today.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(dayKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Set<QuranBadge> get badges => {
        if (dayStreak >= 7) QuranBadge.tilawah7,
        if ([for (var s = 78; s <= 114; s++) s].every(isSurahDone))
          QuranBadge.juz30,
      };

  TilawahState copyWith({
    Set<int>? pagesToday,
    int? target,
    int? khatamDone,
    Set<int>? cyclePages,
    Map<int, int>? surahMax,
    Set<String>? days,
    List<String>? bookmarks,
    bool? rewardedToday,
  }) =>
      TilawahState(
        date: date,
        pagesToday: pagesToday ?? this.pagesToday,
        target: target ?? this.target,
        khatamDone: khatamDone ?? this.khatamDone,
        cyclePages: cyclePages ?? this.cyclePages,
        surahMax: surahMax ?? this.surahMax,
        days: days ?? this.days,
        bookmarks: bookmarks ?? this.bookmarks,
        rewardedToday: rewardedToday ?? this.rewardedToday,
      );
}

/// Hasil menandai satu halaman.
class PageMarkResult {
  const PageMarkResult({
    required this.alreadyRead,
    required this.targetJustReached,
    required this.newBadges,
    required this.khatamJustDone,
  });

  final bool alreadyRead;
  final bool targetJustReached;
  final Set<QuranBadge> newBadges;
  final bool khatamJustDone;
}

class TilawahNotifier extends StateNotifier<TilawahState> {
  TilawahNotifier(
      {DateTime Function()? clock, this.onXp, this.onFirstPage, this.onSurahs})
      : _clock = clock ?? DateTime.now,
        super(_load((clock ?? DateTime.now)()));

  final DateTime Function() _clock;

  /// Dipanggil saat XP bonus target diberikan.
  final void Function(int xp)? onXp;

  /// Dipanggil saat halaman pertama hari ini dibaca (misi harian Qur'an).
  final void Function()? onFirstPage;

  /// Dipanggil dengan surah-surah di halaman yang baru ditandai
  /// (mis. tantangan Al-Mulk).
  final void Function(Set<int> surahs)? onSurahs;

  static const kKhatamDone = _kKhatam;

  static const _kTarget = 'hh_tilawah_target';
  static const _kKhatam = 'hh_khatam_done';
  static const _kCycle = 'hh_khatam_pages';
  static const _kSurahMax = 'hh_surah_max';
  static const _kDays = 'hh_tilawah_days';
  static const _kBookmarks = 'hh_ayat_bookmarks';
  static String _kPages(String day) => 'hh_pages_$day';
  static String _kReward(String day) => 'hh_tilawah_reward_$day';

  static Set<int> _ints(String? raw) =>
      (raw ?? '').split(',').map(int.tryParse).whereType<int>().toSet();

  static TilawahState _load(DateTime now) {
    final today = dayKey(now);
    Map<int, int> surahMax = {};
    try {
      final raw = jsonDecode(PreferencesService.getString(_kSurahMax) ?? '{}');
      if (raw is Map) {
        surahMax = {
          for (final e in raw.entries)
            if (int.tryParse('${e.key}') != null && e.value is int)
              int.parse('${e.key}'): e.value as int,
        };
      }
    } catch (_) {}
    return TilawahState(
      date: today,
      pagesToday: _ints(PreferencesService.getString(_kPages(today))),
      target: PreferencesService.getInt(_kTarget) ?? kDefaultTilawahTarget,
      khatamDone: PreferencesService.getInt(_kKhatam) ?? 0,
      cyclePages: _ints(PreferencesService.getString(_kCycle)),
      surahMax: surahMax,
      days: (PreferencesService.getString(_kDays) ?? '')
          .split(',')
          .where((e) => e.isNotEmpty)
          .toSet(),
      bookmarks: (PreferencesService.getString(_kBookmarks) ?? '')
          .split(',')
          .where((e) => e.contains(':'))
          .toList(),
      rewardedToday: PreferencesService.getBool(_kReward(today)) ?? false,
    );
  }

  void refresh() => state = _load(_clock());

  void _ensureToday() {
    if (state.date != dayKey(_clock())) refresh();
  }

  void setTarget(int pages) {
    final t = pages.clamp(1, 40).toInt();
    PreferencesService.setInt(_kTarget, t);
    state = state.copyWith(target: t);
  }

  /// Tandai halaman mushaf [page] sudah dibaca hari ini.
  PageMarkResult markPage(int page) {
    _ensureToday();
    final p = page.clamp(1, Mushaf.totalPages).toInt();
    final before = state;
    final alreadyRead = before.pagesToday.contains(p);
    final pages = {...before.pagesToday, p};

    var cycle = {...before.cyclePages, p};
    var khatam = before.khatamDone;
    var khatamJustDone = false;
    if (cycle.length >= Mushaf.totalPages) {
      khatam++;
      cycle = {};
      khatamJustDone = true;
    }

    final surahMax = {...before.surahMax};
    for (final seg in Mushaf.segments(p)) {
      if ((surahMax[seg.surah] ?? 0) < seg.to) surahMax[seg.surah] = seg.to;
    }

    final days = {...before.days, before.date};
    final cutoff = dayKey(_clock().subtract(const Duration(days: 60)));
    days.removeWhere((d) => d.compareTo(cutoff) < 0);

    var rewarded = before.rewardedToday;
    final reached = !rewarded && pages.length >= before.target;
    if (reached) rewarded = true;

    PreferencesService.setString(_kPages(before.date), pages.join(','));
    PreferencesService.setString(_kCycle, cycle.join(','));
    PreferencesService.setInt(_kKhatam, khatam);
    PreferencesService.setString(_kSurahMax,
        jsonEncode({for (final e in surahMax.entries) '${e.key}': e.value}));
    PreferencesService.setString(_kDays, (days.toList()..sort()).join(','));
    if (reached) PreferencesService.setBool(_kReward(before.date), true);

    state = before.copyWith(
      pagesToday: pages,
      cyclePages: cycle,
      khatamDone: khatam,
      surahMax: surahMax,
      days: days,
      rewardedToday: rewarded,
    );

    if (before.pagesToday.isEmpty) onFirstPage?.call();
    onSurahs?.call({for (final seg in Mushaf.segments(p)) seg.surah});
    if (reached) onXp?.call(kTilawahTargetXp);

    return PageMarkResult(
      alreadyRead: alreadyRead,
      targetJustReached: reached,
      newBadges: state.badges.difference(before.badges),
      khatamJustDone: khatamJustDone,
    );
  }

  /// Tambah/hapus tanda pada ayat. Mengembalikan `true` bila kini ditandai.
  bool toggleBookmark(int surah, int ayat) {
    final key = '$surah:$ayat';
    final list = [...state.bookmarks];
    final added = !list.remove(key);
    if (added) list.add(key);
    PreferencesService.setString(_kBookmarks, list.join(','));
    state = state.copyWith(bookmarks: list);
    return added;
  }
}

final tilawahProvider =
    StateNotifierProvider<TilawahNotifier, TilawahState>((ref) {
  final daily = ref.read(dailyProgressProvider.notifier);
  return TilawahNotifier(
    onXp: daily.addBonusXp,
    onFirstPage: () => daily.completeMission('quran'),
    onSurahs: (surahs) {
      if (surahs.contains(67)) daily.markAct('mulk');
    },
  );
});
