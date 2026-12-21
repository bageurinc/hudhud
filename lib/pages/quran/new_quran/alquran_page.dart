import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/quran/mushaf/mushaf_page.dart';
import 'package:masjid_app/core/storage/quran_reading_progress_storage.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_verse_search_sheet.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/quran_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/storage/quran_storage.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Rute pembaca Baca Surah untuk [surah], opsional mulai dari [ayat].
String bacaSurahRoute(int surah, {int? ayat}) {
  final base = AppRoutes.quranBaca.replaceFirst(':id', '$surah');
  return ayat == null || ayat <= 1 ? base : '$base?ayat=$ayat';
}

enum _QuranTab { surah, juz, mushaf, bookmark }

/// Tab Al-Qur'an gamified (Stitch "Hudhud - Tab Al-Qur'an").
class AlquranPage extends ConsumerStatefulWidget {
  const AlquranPage({super.key});

  @override
  ConsumerState<AlquranPage> createState() => _AlquranPageState();
}

class _AlquranPageState extends ConsumerState<AlquranPage> {
  _QuranTab _tab = _QuranTab.surah;
  Map<String, dynamic> _lastRead = _readLast();

  /// Bacaan terakhir dari pembaca per ayat; jatuh ke progres lama bila kosong.
  static Map<String, dynamic> _readLast() {
    final last = QuranStorage().getLastRead();
    if ((last['surat'] as int? ?? 0) > 0) return last;
    final p = QuranReadingProgressStorage.getLatest();
    if (p == null || p.mode != QuranReadingMode.ayat) return last;
    return {
      'namaSurat': p.surahName,
      'surat': p.surahNumber,
      'ayat': p.ayatNumber,
    };
  }

  Future<void> _open(String route) async {
    await context.push(route);
    if (!mounted) return;
    ref.read(tilawahProvider.notifier).refresh();
    setState(() => _lastRead = _readLast());
  }

  int? get _lastSurah => _lastRead['surat'] as int?;
  int? get _lastAyat => _lastRead['ayat'] as int?;

  Future<void> _searchVerses() async {
    final selected = await showModalBottomSheet<QuranVerseSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HudhudPlay.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => const QuranVerseSearchSheet(),
    );
    if (selected != null && mounted) {
      await _open(bacaSurahRoute(selected.surah, ayat: selected.ayat));
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(dailyProgressProvider);
    final tilawah = ref.watch(tilawahProvider);
    final surahs = ref.watch(surahListProvider(''));
    final list = surahs.valueOrNull ?? const <SurahModel>[];
    SurahModel? lastSurah;
    for (final s in list) {
      if (s.id == _lastSurah) lastSurah = s;
    }

    return ColoredBox(
      color: HudhudPlay.background,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                onSearch: _searchVerses,
                onBookmarks: () => _open(AppRoutes.tersimpan),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              sliver: SliverList.list(children: [
                QuranStatBar(
                    streak: progress.streak,
                    gems: progress.gems,
                    hearts: progress.hearts,
                    juzLabel: i18n('quran.juz_2', args: {
                      'juzNum':
                          '${(_lastSurah != null && (_lastAyat ?? 0) > 0) ? Mushaf.juzOf(_lastSurah!, _lastAyat!) : 1}'
                    })),
                const SizedBox(height: 20),
                _TargetCard(tilawah: tilawah),
                const SizedBox(height: 16),
                _LastReadCard(
                  surahName:
                      (_lastRead['namaSurat'] as String?)?.isNotEmpty == true
                          ? _lastRead['namaSurat'] as String
                          : null,
                  arabic: lastSurah?.asma,
                  ayat: _lastAyat,
                  surah: _lastSurah,
                  onContinue: () => _open(_lastSurah == null
                      ? bacaSurahRoute(1)
                      : bacaSurahRoute(_lastSurah!, ayat: _lastAyat)),
                ),
                const SizedBox(height: 24),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(children: [
                    for (final (i, t) in _QuranTab.values.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      TabPill(
                        label: switch (t) {
                          _QuranTab.surah => i18n('quran.surah_3'),
                          _QuranTab.juz => i18n('quran.juz'),
                          _QuranTab.mushaf => i18n('quran.mushaf'),
                          _QuranTab.bookmark => i18n('quran.bookmark'),
                        },
                        active: _tab == t,
                        onTap: () => setState(() => _tab = t),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 24),
              ]),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: switch (_tab) {
                _QuranTab.surah => _surahList(surahs, tilawah),
                _QuranTab.juz => _juzList(),
                _QuranTab.mushaf => _mushafList(),
                _QuranTab.bookmark => _bookmarkList(tilawah, list),
              },
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              sliver: SliverToBoxAdapter(
                  child: _Achievements(earned: tilawah.badges)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gap(List<Widget> items) => SliverList.separated(
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (_, i) => items[i],
      );

  Widget _surahList(AsyncValue<List<SurahModel>> async, TilawahState tilawah) {
    return async.when(
      loading: () => SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(
              child: CircularProgressIndicator(
                  color: BerandaColors.primaryContainer)),
        ),
      ),
      error: (_, __) => SliverToBoxAdapter(
          child: _EmptyCard(
              icon: Icons.wifi_off_rounded,
              title: i18n('quran.daftar_surah_belum_dimuat'),
              message: i18n('quran.periksa_koneksi_lalu_coba_lagi'),
              action: i18n('quran.coba_lagi'),
              onAction: () => ref.invalidate(surahListProvider('')))),
      data: (items) => items.isEmpty
          ? SliverToBoxAdapter(
              child: _EmptyCard(
                  icon: Icons.wifi_off_rounded,
                  title: i18n('quran.daftar_surah_belum_dimuat'),
                  message: i18n('quran.periksa_koneksi_lalu_coba_lagi'),
                  action: i18n('quran.coba_lagi'),
                  onAction: () => ref.invalidate(surahListProvider(''))))
          : SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (_, i) {
                final s = items[i];
                final done = tilawah.isSurahDone(s.id);
                final fraction = tilawah.surahFraction(s.id);
                return SurahTile(
                  number: s.id,
                  name: s.nama,
                  subtitle: i18n('quran.ayat_6', args: {
                    'tipe': revelationLabel(s.tipe),
                    'jumlahAyat': '${s.jumlahAyat}'
                  }),
                  arabic: s.asma,
                  style: s.id == _lastSurah && !done
                      ? SurahTileStyle.current
                      : (done ? SurahTileStyle.done : SurahTileStyle.normal),
                  progress: done ? 1 : fraction,
                  onTap: () => _open(bacaSurahRoute(s.id,
                      ayat: s.id == _lastSurah ? _lastAyat : null)),
                );
              },
            ),
    );
  }

  Widget _juzList() => _gap([
        for (final j in kQuranJuzList)
          SurahTile(
            number: j.juzNumber,
            name: j.name,
            subtitle: i18n('quran.halaman_4', args: {
              'startSurahName': j.startSurahName,
              'startAyat': '${j.startAyat}',
              'startPage': '${j.startPage}'
            }),
            arabic: j.arabicName,
            style: SurahTileStyle.normal,
            onTap: () =>
                _open(bacaSurahRoute(j.startSurahNumber, ayat: j.startAyat)),
          ),
      ]);

  /// Dua mushaf bergambar: Standar Indonesia (Kemenag) dan Madinah (KFGQPC).
  /// Keduanya 604 halaman dan berbagi halaman terakhir yang dibaca.
  Widget _mushafList() {
    final lastPage = PreferencesService.getInt(kMushafLastPage);
    String subtitle(String desc) => lastPage != null
        ? i18n('quran.lanjut_halaman_audio_tafsir',
            args: {'lastPage': '$lastPage'})
        : i18n('quran.audio_tafsir', args: {'desc': desc});
    return _gap([
      SurahTile(
        number: 1,
        name: MushafEdition.indonesia.title,
        subtitle: subtitle(i18n('quran.mushaf_kemenag_604_halaman')),
        arabic: '',
        style: SurahTileStyle.current,
        trailingIcon: Icons.chevron_right_rounded,
        onTap: () => _open(mushafRoute(lastPage)),
      ),
      SurahTile(
        number: 2,
        name: MushafEdition.madinah.title,
        subtitle: subtitle(i18n('quran.cetakan_kfgqpc_604_halaman')),
        arabic: '',
        style: SurahTileStyle.normal,
        trailingIcon: Icons.chevron_right_rounded,
        onTap: () => _open(mushafRoute(lastPage, MushafEdition.madinah)),
      ),
    ]);
  }

  Widget _bookmarkList(TilawahState tilawah, List<SurahModel> surahs) {
    if (tilawah.bookmarks.isEmpty) {
      return SliverToBoxAdapter(
        child: _EmptyCard(
          icon: Icons.bookmark_border_rounded,
          title: i18n('quran.belum_ada_ayat_yang_ditandai'),
          message: i18n('quran.saat_membaca_ketuk_ikon_bookmark'),
          action: i18n('quran.mulai_membaca'),
          onAction: () => setState(() => _tab = _QuranTab.surah),
        ),
      );
    }
    final names = {for (final s in surahs) s.id: s};
    return _gap([
      for (final key in tilawah.bookmarks.reversed)
        Builder(builder: (_) {
          final parts = key.split(':');
          final surah = int.tryParse(parts.first) ?? 1;
          final ayat = int.tryParse(parts.last) ?? 1;
          final s = names[surah];
          return SurahTile(
            number: surah,
            name: '${s?.nama ?? 'Surah $surah'} : $ayat',
            subtitle: i18n('quran.juz_halaman', args: {
              'ayat': '${Mushaf.juzOf(surah, ayat)}',
              'ayat2': '${Mushaf.pageOf(surah, ayat)}'
            }),
            arabic: s?.asma ?? '',
            style: SurahTileStyle.current,
            trailingIcon: Icons.bookmark_rounded,
            onTap: () => _open(bacaSurahRoute(surah, ayat: ayat)),
          );
        }),
    ]);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSearch, required this.onBookmarks});
  final VoidCallback onSearch;
  final VoidCallback onBookmarks;

  Widget _boxButton({
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required Color border,
    required String tooltip,
    required VoidCallback onTap,
  }) =>
      Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border, width: 2),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: BerandaColors.secondaryFixedDim,
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: BerandaColors.secondaryFixedDim, width: 2),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BerandaColors.secondaryFixed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.menu_book,
                    size: 21, color: BerandaColors.onSecondaryFixedVariant),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('quran.al_qur_an'),
                      style: HudhudPlay.text(20,
                          weight: FontWeight.w800,
                          height: 22 / 20,
                          letterSpacing: -0.5)),
                  const SizedBox(height: 2),
                  Text(i18n('quran.target_tilawah'),
                      style: HudhudPlay.text(11,
                          weight: FontWeight.w700,
                          color: BerandaColors.primary,
                          height: 14 / 11)),
                ],
              ),
            ),
            _boxButton(
              icon: Icons.search_rounded,
              iconColor: HudhudPlay.inkMuted,
              bg: HudhudPlay.surface,
              border: HudhudPlay.outline,
              tooltip: i18n('quran.cari_ayat'),
              onTap: onSearch,
            ),
            const SizedBox(width: 8),
            _boxButton(
              icon: Icons.bookmark,
              iconColor: BerandaColors.primary,
              bg: HudhudPlay.surface,
              border: HudhudPlay.outline,
              tooltip: i18n('quran.bookmark'),
              onTap: onBookmarks,
            ),
          ]),
        ),
      );
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.tilawah});
  final TilawahState tilawah;

  @override
  Widget build(BuildContext context) {
    final remaining = tilawah.remaining;
    final bubble = remaining == 0
        ? i18n('quran.target_hari_ini_tercapai')
        : i18n('quran.tinggal_halaman_lagi', args: {'remaining': '$remaining'});
    final percent = (tilawah.targetFraction * 100).round();
    final khatam = (tilawah.khatamFraction * 100).floor();
    return PlayCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Container(
              width: 64,
              height: 64,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: BerandaColors.surfaceLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                  fit: BoxFit.cover),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: BerandaColors.tertiaryFixed,
                      border: Border.all(
                          color: BerandaColors.tertiaryFixedDim, width: 2),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(4),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    child: Text(bubble,
                        style: quranLabel(12, BerandaColors.onTertiaryFixed)),
                  ),
                  const SizedBox(height: 8),
                  Text(i18n('quran.target_tilawah'),
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w700, height: 24 / 18)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Text(
                  i18n('quran.pages_today', args: {'read': '${tilawah.pagesReadToday}', 'target': '${tilawah.target}'}),
                  style: quranLabel(14, HudhudPlay.ink)),
            ),
            Text('$percent%', style: quranLabel(12, BerandaColors.primary)),
          ]),
          const SizedBox(height: 8),
          PlayProgressBar(value: tilawah.targetFraction),
          const SizedBox(height: 12),
          Row(children: [
            GoldRing(value: tilawah.khatamFraction, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: i18n('quran.khatam_ke_2',
                          args: {'khatamRound': '${tilawah.khatamRound}'})),
                  TextSpan(
                      text: '$khatam%',
                      style: TextStyle(
                          color: HudhudPlay.ink, fontWeight: FontWeight.w800)),
                ]),
                style: quranLabel(14, HudhudPlay.inkMuted),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: BerandaColors.tertiaryFixed,
                borderRadius: BorderRadius.circular(999),
                border:
                    Border.all(color: BerandaColors.tertiaryFixedDim, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.stars,
                      size: 14, color: BerandaColors.onTertiaryFixed),
                  const SizedBox(width: 4),
                  Text(
                      i18n('quran.xp',
                          args: {'kTilawahTargetXp': '$kTilawahTargetXp'}),
                      style: quranLabel(12, BerandaColors.onTertiaryFixed)),
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _LastReadCard extends StatelessWidget {
  const _LastReadCard({
    required this.surahName,
    required this.arabic,
    required this.ayat,
    required this.surah,
    required this.onContinue,
  });

  final String? surahName;
  final String? arabic;
  final int? ayat;
  final int? surah;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final has = surahName != null && surah != null && (ayat ?? 0) > 0;
    return PlayCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      has
                          ? i18n('quran.terakhir_dibaca')
                          : i18n('quran.mulai_tilawah'),
                      style: quranLabel(12, BerandaColors.primary,
                          letterSpacing: 0.6)),
                  const SizedBox(height: 4),
                  Text(
                      has
                          ? i18n('quran.surah_5',
                              args: {'surahName': '$surahName'})
                          : i18n('quran.surah_al_fatihah'),
                      style: HudhudPlay.text(22,
                          weight: FontWeight.w700, height: 28 / 22)),
                  const SizedBox(height: 4),
                  Text(
                      has
                          ? i18n('quran.ayat_juz', args: {
                              'ayat': '$ayat',
                              'ayat2': '${Mushaf.juzOf(surah!, ayat!)}'
                            })
                          : i18n('quran.ayat_1_juz_1'),
                      style: HudhudPlay.text(14,
                          color: HudhudPlay.inkMuted, height: 20 / 14)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              decoration: BoxDecoration(
                color: BerandaColors.surfaceLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Text(
                  (arabic ?? '').isNotEmpty ? arabic! : (has ? '' : 'الفاتحة'),
                  textDirection: TextDirection.rtl,
                  style: arabicStyle(30, height: 1.25)),
            ),
          ]),
          const SizedBox(height: 16),
          PlayButton(
            label: has ? i18n('quran.lanjut_baca') : i18n('quran.mulai_baca'),
            height: 52,
            leading: const Icon(Icons.play_arrow_rounded,
                color: Colors.white, size: 22),
            gap: 8,
            onPressed: onContinue,
          ),
        ],
      ),
    );
  }
}

enum SurahTileStyle { normal, done, current }

/// Kartu baris surah/juz dengan bintang nomor.
class SurahTile extends StatelessWidget {
  const SurahTile({
    super.key,
    required this.number,
    required this.name,
    required this.subtitle,
    required this.arabic,
    required this.style,
    required this.onTap,
    this.progress = 0,
    this.trailingIcon,
  });

  final int number;
  final String name;
  final String subtitle;
  final String arabic;
  final SurahTileStyle style;
  final double progress;
  final IconData? trailingIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, border, fg) = switch (style) {
      SurahTileStyle.done => (
          BerandaColors.secondaryFixed,
          BerandaColors.secondaryFixedDim,
          BerandaColors.onSecondaryFixedVariant
        ),
      SurahTileStyle.current => (
          BerandaColors.tertiaryFixed,
          BerandaColors.tertiaryFixedDim,
          BerandaColors.onTertiaryFixed
        ),
      SurahTileStyle.normal => (
          BerandaColors.primaryFixed,
          BerandaColors.primaryFixedDim,
          BerandaColors.onPrimaryFixedVariant
        ),
    };
    Widget? status;
    if (trailingIcon != null) {
      status = Icon(trailingIcon, color: BerandaColors.primary, size: 24);
    } else if (progress >= 1) {
      status = Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
            color: BerandaColors.secondaryStrong, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
      );
    } else if (progress > 0) {
      status = GoldRing(value: progress);
    }
    return Semantics(
      button: true,
      label: '$name, $subtitle',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: PlayCard(
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              padding: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border, width: 2),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('$number', style: quranLabel(14, fg)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w700, height: 24 / 18)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(12,
                          color: HudhudPlay.inkMuted, height: 16 / 12)),
                ],
              ),
            ),
            if (arabic.isNotEmpty) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(arabic,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: arabicStyle(24, height: 1.4)),
              ),
            ],
            if (status != null) ...[const SizedBox(width: 16), status],
          ]),
        ),
      ),
    );
  }
}

class _Achievements extends StatelessWidget {
  const _Achievements({required this.earned});
  final Set<QuranBadge> earned;

  @override
  Widget build(BuildContext context) {
    Widget badge(QuranBadge b) {
      final got = earned.contains(b);
      final (fill, border, fg, icon) = switch (b) {
        QuranBadge.tilawah7 => (
            BerandaColors.tertiaryFixed,
            BerandaColors.tertiaryFixedDim,
            BerandaColors.onTertiaryFixed,
            Icons.local_fire_department
          ),
        QuranBadge.juz30 => (
            BerandaColors.secondaryFixed,
            BerandaColors.secondaryFixedDim,
            BerandaColors.onSecondaryFixedVariant,
            Icons.auto_stories
          ),
        QuranBadge.hafalMulk => (
            BerandaColors.tertiaryFixed,
            BerandaColors.tertiaryFixedDim,
            BerandaColors.onTertiaryFixed,
            Icons.psychology_outlined
          ),
      };
      final cardBorder = got ? border : HudhudPlay.outline;
      final pillText = got ? '+50 XP' : i18n('quran.terkunci');
      return Expanded(
        child: Opacity(
          opacity: got ? 1 : .85,
          child: Container(
            padding: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(
              color: cardBorder,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder, width: 2),
            ),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: got ? HudhudPlay.surface : BerandaColors.surfaceLow,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    padding: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: got ? border : HudhudPlay.outline,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: got ? border : HudhudPlay.outline, width: 2),
                    ),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: got ? fill : BerandaColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(got ? icon : Icons.lock,
                          size: got ? 22 : 20,
                          color: got ? fg : HudhudPlay.inkMuted),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 32,
                    child: Center(
                      child: Text(b.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: quranLabel(
                              12, got ? HudhudPlay.ink : HudhudPlay.inkMuted)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: got ? fill : QuranColors.surfaceHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(pillText,
                        style: HudhudPlay.text(10,
                            weight: FontWeight.w800,
                            color: got ? fg : HudhudPlay.inkMuted)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(i18n('quran.pencapaian_qur_an'),
                  style: HudhudPlay.text(18,
                      weight: FontWeight.w800, height: 24 / 18)),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: BerandaColors.tertiaryFixed,
                borderRadius: BorderRadius.circular(999),
                border:
                    Border.all(color: BerandaColors.tertiaryFixedDim, width: 1),
              ),
              child: Text(
                  i18n('quran.terbuka', args: {
                    'done': '${earned.length}',
                    'total': '${QuranBadge.values.length}'
                  }),
                  style: HudhudPlay.text(11,
                      weight: FontWeight.w800,
                      color: BerandaColors.onTertiaryFixed)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              badge(QuranBadge.tilawah7),
              const SizedBox(width: 10),
              badge(QuranBadge.juz30),
              const SizedBox(width: 10),
              badge(QuranBadge.hafalMulk),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Icon(icon, size: 36, color: BerandaColors.primary),
          const SizedBox(height: 8),
          Text(title,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(18,
                  weight: FontWeight.w700, height: 24 / 18)),
          const SizedBox(height: 4),
          Text(message,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(14,
                  color: HudhudPlay.inkMuted, height: 20 / 14)),
          const SizedBox(height: 16),
          PlayButton(
              label: action,
              variant: PlayButtonVariant.secondary,
              uppercase: false,
              labelSize: 14,
              onPressed: onAction),
        ]),
      );
}
