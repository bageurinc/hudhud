import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:masjid_app/core/review/review_prompt.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/quran/tajwid.dart';
import 'package:masjid_app/pages/quran/component/tajwid_legend.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/quran_reading_progress_storage.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/quran/baca/tilawah_selesai_page.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/providers/quran_ayat_providers.dart';
import 'package:masjid_app/providers/quran_ui_settings_provider.dart';
import 'package:masjid_app/providers/tajwid_providers.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/pages/quran/tersimpan/tersimpan_page.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/storage/quran_storage.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Data surah untuk pembaca: meta + daftar ayat.
class SurahReading {
  const SurahReading({
    required this.id,
    required this.name,
    required this.arabic,
    required this.tipe,
    required this.verses,
  });

  final int id;
  final String name;
  final String arabic;
  final String tipe;
  final List<AyatModel> verses;

  static SurahReading? fromRaw(int id, Map<String, dynamic> raw) {
    final list = raw['list'] ?? raw['verses'];
    if (list is! List || list.isEmpty) return null;
    final name = raw['name'];
    String nested(List<String> path) {
      dynamic v = name;
      for (final p in path) {
        if (v is Map) v = v[p];
      }
      return v is String ? v : '';
    }

    return SurahReading(
      id: id,
      name: (raw['nama'] as String?) ?? nested(['transliteration', 'id']),
      arabic: (raw['asma'] as String?) ?? nested(['short']),
      tipe: (raw['tipe'] ?? raw['type'] ?? '').toString(),
      verses: [
        for (final v in list)
          if (v is Map) AyatModel.fromJson(Map<String, dynamic>.from(v)),
      ],
    );
  }
}

final surahReadingProvider =
    FutureProvider.family<SurahReading?, int>((ref, id) async {
  final raw = await ref.watch(surahDetailRawProvider('$id').future);
  return SurahReading.fromRaw(id, raw);
});

/// Pembaca per ayat (Stitch "Hudhud - Baca Surah").
class BacaSurahPage extends ConsumerStatefulWidget {
  const BacaSurahPage({
    super.key,
    required this.surah,
    this.initialAyat = 1,
    @visibleForTesting this.previewPlayingAyat,
  });

  final int surah;
  final int initialAyat;

  /// Hanya untuk screenshot: tampilkan ayat ini sebagai sedang diputar.
  final int? previewPlayingAyat;

  @override
  ConsumerState<BacaSurahPage> createState() => _BacaSurahPageState();
}

const _speeds = [1.0, 1.25, 1.5, 0.75];

class _BacaSurahPageState extends ConsumerState<BacaSurahPage> {
  final _scroll = ItemScrollController();
  final _positions = ItemPositionsListener.create();
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerSub;

  late int _currentAyat = widget.previewPlayingAyat ?? widget.initialAyat;
  int? _playingAyat;
  bool _playing = false;
  bool _repeat = false;
  bool _focusMode = false;
  bool _landscape = false;
  int _speed = 0;
  Timer? _saveTimer;
  SurahReading? _data;

  @override
  void initState() {
    super.initState();
    _playingAyat = widget.previewPlayingAyat;
    _playing = widget.previewPlayingAyat != null;
    _positions.itemPositions.addListener(_onScroll);
  }

  @override
  void dispose() {
    if (_landscape) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    _positions.itemPositions.removeListener(_onScroll);
    _saveTimer?.cancel();
    _saveNow();
    _playerSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  // Item 0 = kartu judul surah; ayat n = item n.
  void _onScroll() {
    if (_playing) return;
    final visible = _positions.itemPositions.value
        .where((p) => p.itemTrailingEdge > 0.12 && p.itemLeadingEdge < 1)
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    if (visible.isEmpty) return;
    final idx = visible.first.index.clamp(1, _data?.verses.length ?? 1);
    if (idx != _currentAyat) {
      setState(() => _currentAyat = idx);
      _scheduleSave();
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _saveNow);
  }

  void _saveNow() {
    final d = _data;
    if (d == null || _currentAyat < 1) return;
    QuranStorage().saveLastRead(
      namaSurat: d.name,
      surat: d.id,
      ayat: _currentAyat,
      totalAyat: d.verses.length,
    );
    QuranReadingProgressStorage.save(QuranReadingProgress(
      mode: QuranReadingMode.ayat,
      surahName: d.name,
      surahNumber: d.id,
      ayatNumber: _currentAyat,
    ));
  }

  void _jumpTo(int ayat, {bool animate = true}) {
    if (!_scroll.isAttached) return;
    final index = ayat <= 1 ? 0 : ayat;
    if (animate) {
      _scroll.scrollTo(
          index: index,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          alignment: 0.02);
    } else {
      _scroll.jumpTo(index: index, alignment: 0.02);
    }
  }

  // ---------------------------------------------------------------- audio

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = AudioPlayer();
    _playerSub = p.playerStateStream.listen((s) {
      if (!mounted) return;
      if (s.processingState == ProcessingState.completed) {
        _onAyatFinished();
      } else if (s.playing != _playing) {
        setState(() => _playing = s.playing);
      }
    });
    _player = p;
    return p;
  }

  Future<void> _play(int ayat) async {
    final d = _data;
    if (d == null || ayat < 1 || ayat > d.verses.length) return;
    final url = d.verses[ayat - 1].audioUrl;
    if (url.isEmpty) return;
    setState(() {
      _playingAyat = ayat;
      _currentAyat = ayat;
      _playing = true;
    });
    _jumpTo(ayat);
    _scheduleSave();
    try {
      final p = _ensurePlayer();
      await p.setUrl(url);
      await p.setSpeed(_speeds[_speed]);
      await p.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _playing = false);
      ScaffoldMessenger.of(context).showSnackBar(HudhudSnackBar(
          content: Text(i18n('quran.audio_belum_bisa_diputar_periksa'))));
    }
  }

  void _onAyatFinished() {
    final current = _playingAyat;
    final total = _data?.verses.length ?? 0;
    if (current == null) return;
    if (_repeat) {
      _play(current);
    } else if (current < total) {
      _play(current + 1);
    } else {
      setState(() => _playing = false);
    }
  }

  Future<void> _togglePlay([int? ayat]) async {
    final target = ayat ?? _playingAyat ?? _currentAyat;
    if (_playingAyat == target && _player != null) {
      if (_playing) {
        await _player!.pause();
        setState(() => _playing = false);
      } else {
        setState(() => _playing = true);
        await _player!.play();
      }
      return;
    }
    await _play(target);
  }

  Future<void> _cycleSpeed() async {
    setState(() => _speed = (_speed + 1) % _speeds.length);
    await _player?.setSpeed(_speeds[_speed]);
  }

  // ------------------------------------------------------------ halaman

  void _markPage() {
    final d = _data;
    if (d == null) return;
    HapticFeedback.mediumImpact();
    final page = Mushaf.pageOf(d.id, _currentAyat);
    final result = ref.read(tilawahProvider.notifier).markPage(page);
    final tilawah = ref.read(tilawahProvider);
    if (result.targetJustReached) {
      _saveNow();
      context.push(AppRoutes.quranSelesai,
          extra: TilawahSelesaiArgs(
            pages: tilawah.pagesReadToday,
            newBadges: result.newBadges,
          ));
      ReviewPrompt.maybePrompt(delay: const Duration(seconds: 3));
    }
    final segments = Mushaf.segments(page);
    final nextPage = (page + 1).clamp(1, Mushaf.totalPages);
    final nextStart = Mushaf.segments(nextPage).first;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (!result.targetJustReached) {
      messenger.showSnackBar(HudhudSnackBar(
        content: Text(result.alreadyRead
            ? i18n('quran.halaman_sudah_ditandai_hari_ini',
                args: {'page': '$page'})
            : i18n('quran.halaman_selesai_halaman_hari_ini', args: {
                'page': '$page',
                'pagesReadToday': '${tilawah.pagesReadToday}',
                'target': '${tilawah.target}'
              })),
        action: nextStart.surah != d.id && d.id < Mushaf.totalSurah
            ? SnackBarAction(
                label: i18n('quran.surah_berikutnya'),
                textColor: const Color(0xFFFFDEA6),
                onPressed: () =>
                    context.pushReplacement(bacaSurahRoute(d.id + 1)))
            : null,
      ));
    }
    final lastHere = segments.where((s) => s.surah == d.id);
    if (nextStart.surah == d.id && lastHere.isNotEmpty) {
      setState(() => _currentAyat = nextStart.from);
      _jumpTo(nextStart.from);
      _scheduleSave();
    }
  }

  // ---------------------------------------------------------------- UI

  void _shareAyat(SurahReading d, AyatModel a) {
    WorshipShareHelper.share(
      text: i18n('quran.qs_dibagikan_dari_hudhud', args: {
        'arab': '${a.arab}',
        'latin': '${a.latin}',
        'arti': '${a.arti}',
        'd': '${d.name}',
        'id': '${d.id}',
        'ayat': '${a.ayat}'
      }),
      subject: i18n('quran.qs', args: {'d': '${d.name}', 'ayat': '${a.ayat}'}),
    );
  }

  void _toggleBookmark(int ayat) {
    final added =
        ref.read(tilawahProvider.notifier).toggleBookmark(widget.surah, ayat);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(HudhudSnackBar(
          duration: const Duration(seconds: 2),
          content: Text(added
              ? i18n('quran.ayat_disimpan_ke_bookmark', args: {'ayat': '$ayat'})
              : i18n('quran.bookmark_ayat_dihapus', args: {'ayat': '$ayat'}))));
  }

  void _enterFocusMode() {
    setState(() => _focusMode = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(HudhudSnackBar(
        content: const Text(
          'Mode fokus aktif • Ketuk 1x tampilkan menu, 2x layar mendatar',
        ),
      ));
  }

  void _toggleLandscape() {
    setState(() => _landscape = !_landscape);
    SystemChrome.setPreferredOrientations(_landscape
        ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
        : [DeviceOrientation.portraitUp]);
  }

  Future<void> _openTextSettings() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: HudhudPlay.background,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => const _TextSettingsSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(surahReadingProvider(widget.surah));
    final tilawah = ref.watch(tilawahProvider);
    final settings = ref.watch(quranUiSettingsProvider);
    // Tajwid dari server (hasil verifikasi CMS); gagal/offline = mesin lokal.
    final tajwidSurah = settings.showTajwid
        ? ref.watch(tajwidSurahProvider(widget.surah)).valueOrNull
        : null;
    if (settings.showTajwid) ref.watch(tajwidHukumProvider);
    final data = async.valueOrNull;
    if (data != null && _data == null) {
      _data = data;
      _currentAyat = _currentAyat.clamp(1, data.verses.length);
    }
    final total = data?.verses.length ?? Mushaf.verseCount(widget.surah);
    final name =
        data?.name ?? i18n('quran.surah_2', args: {'surah': '${widget.surah}'});

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          if (!_focusMode) ...[
            _ReaderHeader(
              title: name,
              subtitle: i18n('quran.juz_ayat', args: {
                '_currentAyat': '${Mushaf.juzOf(widget.surah, _currentAyat)}',
                '_currentAyat2': '$_currentAyat',
                'total': '$total'
              }),
              focusMode: _focusMode,
              bookmarked: tilawah.isBookmarked(widget.surah, _currentAyat),
              onBack: () => context.canPop() ? context.pop() : context.go('/'),
              onFocus: _enterFocusMode,
              onBookmark: () => _toggleBookmark(_currentAyat),
              onText: _openTextSettings,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: _PagesStrip(tilawah: tilawah),
            ),
          ],
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _focusMode
                  ? () => setState(() => _focusMode = false)
                  : null,
              onDoubleTap: _toggleLandscape,
              child: Stack(children: [
              Positioned.fill(
                child: async.when(
                  loading: () => Center(
                      child: CircularProgressIndicator(
                          color: BerandaColors.primaryContainer)),
                  error: (_, __) => _retry(),
                  data: (d) => d == null
                      ? _retry()
                      : ScrollablePositionedList.separated(
                          itemScrollController: _scroll,
                          itemPositionsListener: _positions,
                          initialScrollIndex:
                              widget.initialAyat <= 1 ? 0 : widget.initialAyat,
                          initialAlignment: 0,
                          padding: EdgeInsets.fromLTRB(
                              20, 4, 20, _focusMode ? 32 : 168),
                          itemCount: d.verses.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 16),
                          itemBuilder: (_, i) {
                            if (i == 0) return _SurahTitleCard(data: d);
                            final a = d.verses[i - 1];
                            final active = _playingAyat == a.ayat;
                            return AyatCard(
                              ayat: a,
                              tajwid: tajwidSurah?[a.ayat],
                              active: active,
                              playing: active && _playing,
                              bookmarked: tilawah.isBookmarked(d.id, a.ayat),
                              focusMode: _focusMode,
                              settings: settings,
                              onPlay: () => _togglePlay(a.ayat),
                              onBookmark: () => _toggleBookmark(a.ayat),
                              onShare: () => _shareAyat(d, a),
                              onTafsir: () =>
                                  context.push(tafsirRoute(d.id, a.ayat)),
                              onLongPress: () {
                                HapticFeedback.mediumImpact();
                                showAyatSaveSheet(context, ref, d.id, a.ayat);
                              },
                            );
                          },
                        ),
                ),
              ),
              if (!_focusMode)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _BottomDock(
                  surahName: name,
                  ayat: _playingAyat ?? _currentAyat,
                  playing: _playing,
                  repeat: _repeat,
                  speed: _speeds[_speed],
                  onPrev: () => _play(
                      ((_playingAyat ?? _currentAyat) - 1).clamp(1, total)),
                  onNext: () => _play(
                      ((_playingAyat ?? _currentAyat) + 1).clamp(1, total)),
                  onPlay: () => _togglePlay(),
                  onRepeat: () => setState(() => _repeat = !_repeat),
                  onSpeed: _cycleSpeed,
                  onMark: data == null ? null : _markPage,
                ),
              ),
            ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _retry() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.wifi_off_rounded,
                size: 36, color: BerandaColors.primary),
            const SizedBox(height: 8),
            Text(i18n('quran.ayat_belum_dimuat'),
                style: HudhudPlay.text(18, weight: FontWeight.w700)),
            const SizedBox(height: 16),
            PlayButton(
              label: i18n('quran.coba_lagi'),
              uppercase: false,
              labelSize: 14,
              variant: PlayButtonVariant.secondary,
              onPressed: () =>
                  ref.invalidate(surahDetailRawProvider('${widget.surah}')),
            ),
          ]),
        ),
      );
}

class _ReaderHeader extends StatelessWidget {
  const _ReaderHeader({
    required this.title,
    required this.subtitle,
    required this.focusMode,
    required this.bookmarked,
    required this.onBack,
    required this.onFocus,
    required this.onBookmark,
    required this.onText,
  });

  final String title;
  final String subtitle;
  final bool focusMode;
  final bool bookmarked;
  final VoidCallback onBack;
  final VoidCallback onFocus;
  final VoidCallback onBookmark;
  final VoidCallback onText;

  BoxDecoration _box({Color? bg, Color? border}) {
    final c = border ?? HudhudPlay.outline;
    final side = BorderSide(color: c, width: 2);
    return BoxDecoration(
      color: bg ?? HudhudPlay.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border(
        top: side,
        left: side,
        right: side,
        bottom: BorderSide(color: c, width: 4),
      ),
    );
  }

  Widget _btn(String label, Widget child, VoidCallback onTap,
          {Color? bg, Color? border}) =>
      Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: _box(bg: bg, border: border),
            child: child,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: HudhudPlay.background.withValues(alpha: .95),
          border: Border(
            bottom: BorderSide(
                color: HudhudPlay.outline.withValues(alpha: .6), width: 2),
          ),
        ),
        child: Row(children: [
          _btn(
              i18n('quran.kembali'),
              Icon(Icons.arrow_back_rounded, size: 20, color: HudhudPlay.ink),
              onBack),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w800,
                        height: 1,
                        letterSpacing: -0.2)),
                const SizedBox(height: 3),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: quranLabel(12, HudhudPlay.inkMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: focusMode,
            label: 'Fokus',
            child: GestureDetector(
              onTap: onFocus,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: _box(
                  bg: focusMode
                      ? BerandaColors.secondaryFixed
                      : HudhudPlay.surface,
                  border: focusMode ? BerandaColors.secondary : null,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.center_focus_strong_outlined,
                      size: 18,
                      color: focusMode
                          ? BerandaColors.onSecondaryFixedVariant
                          : BerandaColors.secondary),
                  const SizedBox(width: 5),
                  Text('Fokus',
                      style: quranLabel(
                          12,
                          focusMode
                              ? BerandaColors.onSecondaryFixedVariant
                              : HudhudPlay.ink)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _btn(
              i18n('quran.bookmark'),
              Icon(
                  bookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 20,
                  color: bookmarked
                      ? BerandaColors.primary
                      : HudhudPlay.inkMuted),
              onBookmark),
          const SizedBox(width: 6),
          _btn(
              i18n('quran.pengaturan_teks'),
              Text(i18n('quran.aa'),
                  style: HudhudPlay.text(15,
                      weight: FontWeight.w800, color: BerandaColors.primary)),
              onText),
        ]),
      );
}

class _PagesStrip extends StatelessWidget {
  const _PagesStrip({required this.tilawah});
  final TilawahState tilawah;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Row(children: [
          Text('${tilawah.pagesReadToday}/${tilawah.target} halaman',
              style: quranLabel(12, HudhudPlay.inkMuted)),
          const SizedBox(width: 8),
          Expanded(
            child: PlayProgressBar(
              value: tilawah.targetFraction,
              height: 12,
              track: BerandaColors.surfaceContainer,
              borderColor: HudhudPlay.outline.withValues(alpha: .5),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: BerandaColors.tertiaryFixed,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: BerandaColors.tertiaryFixedDim),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.diamond_outlined,
                  size: 15, color: BerandaColors.tertiary),
              const SizedBox(width: 4),
              Text(
                  i18n('quran.xp',
                      args: {'kTilawahTargetXp': '$kTilawahTargetXp'}),
                  style: quranLabel(12, BerandaColors.onTertiaryFixed)),
            ]),
          ),
        ]),
      );
}

class _SurahTitleCard extends StatelessWidget {
  const _SurahTitleCard({required this.data});
  final SurahReading data;

  @override
  Widget build(BuildContext context) {
    final showBasmalah = data.id != 1 && data.id != 9;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: HudhudPlay.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudhudPlay.outline, width: 2),
      ),
      child: Column(children: [
        SizedBox(
          height: 56,
          child: Stack(alignment: Alignment.center, children: [
            Opacity(
              opacity: .15,
              child: CustomPaint(
                size: const Size(56, 56),
                painter: _StarShapePainter(BerandaColors.primary),
              ),
            ),
            Text('سورة ${data.arabic}',
                textDirection: TextDirection.rtl,
                style: arabicStyle(28, height: 1.3)),
          ]),
        ),
        const SizedBox(height: 4),
        Text(
            i18n('quran.ayat', args: {
              'tipe': '${revelationLabel(data.tipe)}',
              'versesCount': '${data.verses.length}'
            }),
            style: quranLabel(12, HudhudPlay.inkMuted)),
        if (showBasmalah) ...[
          const SizedBox(height: 16),
          Container(
            height: 2,
            color: BerandaColors.surfaceContainer,
          ),
          const SizedBox(height: 16),
          Text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: arabicStyle(22, height: 2, weight: FontWeight.w400)),
        ],
      ]),
    );
  }
}

class _StarShapePainter extends CustomPainter {
  _StarShapePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      eightPointStar(size.center(Offset.zero), size.width * .36),
      Paint()..color = color);

  @override
  bool shouldRepaint(_StarShapePainter old) => old.color != color;
}

/// Kartu satu ayat.
class AyatCard extends StatelessWidget {
  const AyatCard({
    super.key,
    required this.ayat,
    required this.active,
    required this.playing,
    required this.bookmarked,
    required this.settings,
    required this.onPlay,
    required this.onBookmark,
    required this.onShare,
    this.focusMode = false,
    this.onTafsir,
    this.onLongPress,
    this.tajwid,
  });

  final AyatModel ayat;

  /// Anotasi tajwid dari server (CMS) untuk ayat ini; null = mesin lokal.
  final TajwidAyat? tajwid;
  final bool focusMode;
  final VoidCallback? onTafsir;

  /// Tekan lama: simpan dengan label & catatan.
  final VoidCallback? onLongPress;
  final bool active;
  final bool playing;
  final bool bookmarked;
  final QuranUiSettings settings;
  final VoidCallback onPlay;
  final VoidCallback onBookmark;
  final VoidCallback onShare;

  Widget _iconBtn(String label, IconData icon, VoidCallback onTap,
          {bool filled = false, Color? color}) {
    final border = filled ? BerandaColors.primary : HudhudPlay.outline;
    final side = BorderSide(color: border, width: 2);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: filled
                ? BerandaColors.primaryContainer
                : BerandaColors.surfaceLow,
            borderRadius: BorderRadius.circular(10),
            border: Border(
              top: side,
              left: side,
              right: side,
              bottom: BorderSide(color: border, width: 4),
            ),
          ),
          child: Icon(icon,
              size: 18,
              color: filled ? Colors.white : (color ?? HudhudPlay.inkMuted)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final arabicSize = settings.arabicFontSize + 4;
    final bodySize = settings.translationFontSize + .5;
    return GestureDetector(
      onLongPress: onLongPress,
      child: _card(arabicSize, bodySize),
    );
  }

  Widget _card(double arabicSize, double bodySize) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: active ? BerandaColors.surfaceLow : HudhudPlay.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: active ? BerandaColors.primaryContainer : HudhudPlay.outline,
            width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            StarBadge(
              label: '${ayat.ayat}',
              size: 40,
              fill: active
                  ? BerandaColors.primaryContainer
                  : BerandaColors.surfaceLow,
              border: active
                  ? BerandaColors.primaryContainer
                  : QuranColors.surfaceHighest,
              fg: active ? Colors.white : HudhudPlay.ink,
            ),
            const Spacer(),
            if (active && playing)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: BerandaColors.primaryFixed,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.graphic_eq_rounded,
                      size: 14, color: BerandaColors.onPrimaryFixedVariant),
                  const SizedBox(width: 4),
                  Text(i18n('quran.sedang_diputar'),
                      style:
                          quranLabel(12, BerandaColors.onPrimaryFixedVariant)),
                ]),
              ),
          ]),
          const SizedBox(height: 16),
          if (settings.showTajwid)
            Text.rich(
                TextSpan(
                    children: Tajwid.spans(ayat.arab,
                        dark: HudhudPlay.dark, remote: tajwid)),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: arabicStyle(arabicSize,
                    height: 2.1, weight: FontWeight.w400))
          else
            Text(ayat.arab,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: arabicStyle(arabicSize,
                    height: 2.1, weight: FontWeight.w400)),
          if (!focusMode && settings.showLatin && ayat.latin.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(ayat.latin,
                style: HudhudPlay.text(bodySize,
                        color: BerandaColors.primary, height: 20 / 14)
                    .copyWith(
                        fontStyle: FontStyle.italic,
                        fontFamilyFallback: const ['Roboto'])),
          ],
          if (!focusMode &&
              settings.showTranslation &&
              ayat.arti.isNotEmpty) ...[
            SizedBox(height: settings.showLatin ? 6 : 16),
            Text(ayat.arti,
                style: HudhudPlay.text(bodySize, height: 20 / 14)
                    .copyWith(fontFamilyFallback: const ['Roboto'])),
          ],
          if (!focusMode) ...[
            const SizedBox(height: 16),
            Container(
              height: 2,
              color: active
                  ? BerandaColors.primaryFixed
                  : BerandaColors.surfaceContainer,
            ),
            const SizedBox(height: 12),
            Row(children: [
              _iconBtn(
                  playing
                      ? i18n('quran.jeda_ayat', args: {'ayat': '${ayat.ayat}'})
                      : i18n('quran.putar_ayat',
                          args: {'ayat': '${ayat.ayat}'}),
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  onPlay,
                  filled: active),
              const SizedBox(width: 8),
              _iconBtn(
                  bookmarked
                      ? i18n('quran.hapus_bookmark_ayat',
                          args: {'ayat': '${ayat.ayat}'})
                      : i18n('quran.simpan_ayat',
                          args: {'ayat': '${ayat.ayat}'}),
                  bookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  onBookmark,
                  color: bookmarked ? BerandaColors.primary : null),
              const SizedBox(width: 8),
              _iconBtn(
                  i18n('quran.bagikan_ayat', args: {'ayat': '${ayat.ayat}'}),
                  Icons.share_outlined,
                  onShare),
              const Spacer(),
              if (onTafsir != null)
                Semantics(
                  button: true,
                  label:
                      i18n('quran.tafsir_ayat', args: {'ayat': '${ayat.ayat}'}),
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: onTafsir,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: BerandaColors.surfaceLow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border(
                          top: BorderSide(color: HudhudPlay.outline, width: 2),
                          left: BorderSide(color: HudhudPlay.outline, width: 2),
                          right:
                              BorderSide(color: HudhudPlay.outline, width: 2),
                          bottom:
                              BorderSide(color: HudhudPlay.outline, width: 4),
                        ),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.menu_book_outlined,
                            size: 16, color: HudhudPlay.inkMuted),
                        const SizedBox(width: 6),
                        Text('Tafsir',
                            style: quranLabel(12, HudhudPlay.inkMuted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.surahName,
    required this.ayat,
    required this.playing,
    required this.repeat,
    required this.speed,
    required this.onPrev,
    required this.onNext,
    required this.onPlay,
    required this.onRepeat,
    required this.onSpeed,
    required this.onMark,
  });

  final String surahName;
  final int ayat;
  final bool playing;
  final bool repeat;
  final double speed;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPlay;
  final VoidCallback onRepeat;
  final VoidCallback onSpeed;
  final VoidCallback? onMark;

  Widget _small(String label, IconData icon, VoidCallback onTap,
          {double size = 20, bool active = false}) =>
      Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: active ? BerandaColors.primaryFixed : null,
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                size: size,
                color: active ? BerandaColors.primary : HudhudPlay.inkMuted),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final speedLabel =
        '${speed == speed.roundToDouble() ? speed.toInt() : speed}x';
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 8, 20, 16 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            HudhudPlay.background,
            HudhudPlay.background,
            Color(0x00FFF8F6)
          ],
          stops: [0, .6, 1],
        ),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: HudhudPlay.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: HudhudPlay.outline, width: 2),
              left: BorderSide(color: HudhudPlay.outline, width: 2),
              right: BorderSide(color: HudhudPlay.outline, width: 2),
              bottom: BorderSide(color: HudhudPlay.outline, width: 4),
            ),
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: BerandaColors.tertiaryFixed,
                shape: BoxShape.circle,
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Icon(Icons.record_voice_over_outlined,
                  size: 20, color: BerandaColors.onTertiaryFixed),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('quran.mishary_rashid'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: quranLabel(12, HudhudPlay.ink)),
                  Text('$surahName • $ayat',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(12,
                          color: HudhudPlay.inkMuted, height: 16 / 12)),
                ],
              ),
            ),
            _small(i18n('quran.ayat_sebelumnya'), Icons.skip_previous_rounded,
                onPrev),
            const SizedBox(width: 6),
            SizedBox(
              width: 44,
              child: PlayButton(
                label: '',
                leading: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 24),
                height: 44,
                padding: 0,
                semanticLabel: playing
                    ? i18n('quran.jeda_audio')
                    : i18n('quran.putar_audio'),
                onPressed: onPlay,
              ),
            ),
            const SizedBox(width: 6),
            _small(
                i18n('quran.ayat_berikutnya'), Icons.skip_next_rounded, onNext),
            const SizedBox(width: 6),
            _small(i18n('quran.ulangi'), Icons.repeat_rounded, onRepeat,
                size: 18, active: repeat),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label:
                  i18n('quran.kecepatan', args: {'speedLabel': '$speedLabel'}),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onSpeed,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: BerandaColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: HudhudPlay.outline),
                  ),
                  child:
                      Text(speedLabel, style: quranLabel(12, HudhudPlay.ink)),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: BerandaColors.surfaceLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: HudhudPlay.outline.withValues(alpha: .8), width: 2),
          ),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Selesai membaca halaman ini?',
                      style: quranLabel(12, HudhudPlay.inkMuted)),
                  Text('Direkomendasikan di akhir bacaan',
                      style: HudhudPlay.text(11,
                          color: HudhudPlay.inkMuted.withValues(alpha: .8))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: i18n('quran.tandai_selesai_halaman_ini'),
              child: GestureDetector(
                onTap: onMark,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: HudhudPlay.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      top: BorderSide(color: HudhudPlay.outline, width: 2),
                      left: BorderSide(color: HudhudPlay.outline, width: 2),
                      right: BorderSide(color: HudhudPlay.outline, width: 2),
                      bottom: BorderSide(color: HudhudPlay.outline, width: 4),
                    ),
                  ),
                  child: Text('Tandai Selesai',
                      style: quranLabel(12, HudhudPlay.inkMuted)),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _TextSettingsSheet extends ConsumerWidget {
  const _TextSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(quranUiSettingsProvider);
    final n = ref.read(quranUiSettingsProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(i18n('quran.tampilan_bacaan'),
                style: HudhudPlay.text(18, weight: FontWeight.w700)),
            const SizedBox(height: 16),
            Text(
                i18n('quran.ukuran_huruf_arab', args: {
                  'arabicFontSize': '${s.arabicFontSize.round() + 4}'
                }),
                style: quranLabel(14, HudhudPlay.inkMuted)),
            Slider(
              value: s.arabicFontSize.clamp(18, 40).toDouble(),
              min: 18,
              max: 40,
              divisions: 11,
              activeColor: BerandaColors.primaryContainer,
              onChanged: n.updateArabicFontSize,
            ),
            Text(
                i18n('quran.ukuran_terjemahan', args: {
                  'translationFontSize': '${s.translationFontSize.round()}'
                }),
                style: quranLabel(14, HudhudPlay.inkMuted)),
            Slider(
              value: s.translationFontSize.clamp(11, 22).toDouble(),
              min: 11,
              max: 22,
              divisions: 11,
              activeColor: BerandaColors.primaryContainer,
              onChanged: n.updateTranslationFontSize,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: BerandaColors.primaryContainer,
              title: Text(i18n('quran.tampilkan_latin'),
                  style: HudhudPlay.text(16, weight: FontWeight.w700)),
              value: s.showLatin,
              onChanged: n.toggleLatin,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: BerandaColors.primaryContainer,
              title: Text(i18n('quran.tampilkan_terjemahan'),
                  style: HudhudPlay.text(16, weight: FontWeight.w700)),
              value: s.showTranslation,
              onChanged: n.toggleTranslation,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: BerandaColors.primaryContainer,
              title: Text(context.t('quran.tajwid_berwarna'),
                  style: HudhudPlay.text(16, weight: FontWeight.w700)),
              subtitle: Text(context.t('quran.tajwid_berwarna_desc'),
                  style: quranLabel(12, HudhudPlay.inkMuted,
                      weight: FontWeight.w500)),
              value: s.showTajwid,
              onChanged: n.toggleTajwid,
            ),
            if (s.showTajwid)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: BerandaColors.primaryStrong),
                  onPressed: () => showTajwidLegendSheet(context),
                  icon: const Icon(Icons.palette_outlined, size: 18),
                  label: Text(context.t('quran.tajwid_lihat_legenda'),
                      style: HudhudPlay.text(14, weight: FontWeight.w800)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
