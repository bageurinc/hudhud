import 'package:masjid_app/components/hudhud_toast.dart';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/quran/tajwid.dart';
import 'package:masjid_app/pages/quran/component/tajwid_legend.dart';
import 'package:masjid_app/providers/quran_ui_settings_provider.dart';
import 'package:masjid_app/providers/tajwid_providers.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/mushaf/ayat_sheet.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/providers/quran_page_providers.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Halaman terakhir yang dibuka di pembaca mushaf.
const kMushafLastPage = 'hh_mushaf_last_page';

/// Dua mushaf bergambar: Standar Indonesia (Kemenag) dan Madinah (KFGQPC).
enum MushafEdition {
  indonesia('assets/img/quran/quran-page.json', 'Mushaf Standar Indonesia'),
  madinah('assets/img/quran/quran-page-madinah.json', 'Mushaf Madinah');

  const MushafEdition(this.asset, this._title);

  /// Metadata cadangan (offline) sekaligus kunci `quranPageListProvider`.
  final String asset;
  final String _title;
  String get title => tOr('quran.edition.$name', _title);

  static MushafEdition parse(String? value) =>
      value == 'madinah' ? madinah : indonesia;
}

String mushafRoute(
    [int? page, MushafEdition edition = MushafEdition.indonesia]) {
  final query = [
    if (page != null) 'hal=$page',
    if (edition != MushafEdition.indonesia) 'mode=${edition.name}',
  ];
  return query.isEmpty
      ? AppRoutes.quranMushaf
      : '${AppRoutes.quranMushaf}?${query.join('&')}';
}

const _ink = Color(0xFF2B1A14);

/// "12" -> "١٢".
String arabicDigits(int n) => n
    .toString()
    .split('')
    .map((c) => String.fromCharCode(0x0660 + int.parse(c)))
    .join();

/// Mushaf bergambar dalam tampilan Stitch "Hudhud - Mushaf": Standar
/// Indonesia (`/mushaf/indonesia/pages`) atau Madinah KFGQPC
/// (`/mushaf/madinah/pages`, dirender dari font resmi KFGQPC). Keduanya 604
/// halaman yang sejalan dengan [Mushaf], jadi audio, tafsir, dan tanda ayat
/// memakai pemetaan yang sama. Pilihan mushaf di panel bawah berganti tanpa
/// meninggalkan halaman yang sedang dibaca.
class MushafStandarPage extends ConsumerStatefulWidget {
  const MushafStandarPage({
    super.key,
    this.initialPage,
    this.edition = MushafEdition.indonesia,
  });

  final int? initialPage;
  final MushafEdition edition;

  @override
  ConsumerState<MushafStandarPage> createState() => _MushafStandarPageState();
}

class _MushafStandarPageState extends ConsumerState<MushafStandarPage> {
  late MushafEdition _edition = widget.edition;
  late int? _initialPage = widget.initialPage;

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(quranPageListProvider(_edition.asset)).valueOrNull;
    if (pages == null) {
      return Scaffold(
        backgroundColor: HudhudPlay.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    // Daftar berisi 620 entri; beberapa halaman akhir terulang. Ambil satu
    // gambar per nomor halaman.
    final images = <int, String>{};
    final sequences = <int, int>{};
    for (final p in pages) {
      final hal = int.tryParse('${p['hal']}');
      final file = '${p['file'] ?? ''}';
      if (hal != null && file.isNotEmpty) {
        images.putIfAbsent(hal, () => file);
        sequences.putIfAbsent(hal, () => int.tryParse('${p['id']}') ?? hal);
      }
    }
    return MushafPage(
      initialPage: _initialPage,
      images: images,
      sequences: sequences,
      edition: _edition,
      // Halaman terakhir tersimpan di kMushafLastPage, jadi ganti mushaf
      // melanjutkan halaman yang sama.
      onEdition: (e) => setState(() {
        _edition = e;
        _initialPage = null;
      }),
    );
  }
}

/// Pembaca mushaf per halaman (Stitch "Hudhud - Mushaf"): 604 halaman, geser
/// untuk pindah halaman. Tanpa [images]: teks Utsmani, pilih ayat untuk
/// tafsir/audio. Dengan [images]: gambar halaman mushaf.
class MushafPage extends ConsumerStatefulWidget {
  const MushafPage({
    super.key,
    this.initialPage,
    this.images,
    this.sequences,
    this.edition,
    this.onEdition,
  });

  final int? initialPage;

  /// Nomor halaman -> URL gambar halaman.
  final Map<int, String>? images;

  /// Nomor halaman -> urutan halaman di D1 (kunci koordinat ayat).
  final Map<int, int>? sequences;

  /// Mushaf yang tampil; dengan [onEdition] panel bawah menampilkan pilihan
  /// Madinah / Indonesia seperti desain Stitch.
  final MushafEdition? edition;
  final ValueChanged<MushafEdition>? onEdition;

  @override
  ConsumerState<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends ConsumerState<MushafPage> {
  late int _page =
      (widget.initialPage ?? PreferencesService.getInt(kMushafLastPage) ?? 1)
          .clamp(1, Mushaf.totalPages)
          .toInt();
  late final PageController _pager = PageController(initialPage: _page - 1);

  /// Ayat terpilih (`surah`, `ayat`) — disorot dan dipakai tombol Tafsir.
  (int, int)? _selected;

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerSub;
  bool _playing = false;
  bool _focusMode = false;
  bool _landscape = false;
  List<(int, int)> _queue = const [];

  @override
  void dispose() {
    if (_landscape) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    _pager.dispose();
    _playerSub?.cancel();
    _player?.dispose();
    super.dispose();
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

  (int, int) get _target {
    final sel = _selected;
    if (sel != null && Mushaf.pageOf(sel.$1, sel.$2) == _page) return sel;
    final first = Mushaf.segments(_page).first;
    return (first.surah, first.from);
  }

  void _onPageChanged(int index) {
    final next = index + 1;
    final prev = _page;
    // Halaman yang ditinggalkan maju dihitung sudah dibaca.
    if (next == prev + 1) {
      ref.read(tilawahProvider.notifier).markPage(prev);
    }
    PreferencesService.setInt(kMushafLastPage, next);
    _stop();
    setState(() {
      _page = next;
      _selected = null;
    });
  }

  void _jump(int page) {
    _pager.jumpToPage(page - 1);
  }

  void _select(int surah, int ayat) {
    HapticFeedback.selectionClick();
    setState(() => _selected = (surah, ayat));
  }

  void _openAyat(int surah, int ayat) {
    _select(surah, ayat);
    showMushafAyatSheet(context, surah, ayat);
  }

  // ------------------------------------------------------------- audio

  void _stop() {
    _player?.stop();
    _queue = const [];
    if (_playing) setState(() => _playing = false);
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _stop();
      return;
    }
    final t = _target;
    _queue = [
      for (final s in Mushaf.segments(_page))
        for (var a = s.from; a <= s.to; a++)
          if (s.surah > t.$1 || (s.surah == t.$1 && a >= t.$2)) (s.surah, a),
    ];
    await _playNext();
  }

  Future<void> _playNext() async {
    if (_queue.isEmpty) {
      if (mounted) setState(() => _playing = false);
      return;
    }
    final (surah, ayat) = _queue.first;
    _queue = _queue.sublist(1);
    final d = ref.read(surahReadingProvider(surah)).valueOrNull;
    final url = (d != null && ayat <= d.verses.length)
        ? d.verses[ayat - 1].audioUrl
        : '';
    if (url.isEmpty) return _playNext();
    setState(() {
      _playing = true;
      _selected = (surah, ayat);
    });
    try {
      final p = _player ??= AudioPlayer();
      _playerSub ??= p.playerStateStream.listen((s) {
        if (s.processingState == ProcessingState.completed && _playing) {
          _playNext();
        }
      });
      await p.setUrl(url);
      await p.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _playing = false);
      ScaffoldMessenger.of(context).showSnackBar(HudhudSnackBar(
          content: Text(i18n('quran.audio_belum_bisa_diputar_periksa'))));
    }
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final tilawah = ref.watch(tilawahProvider);
    final target = _target;
    final head = ref.watch(surahReadingProvider(target.$1)).valueOrNull;
    final title = i18n('quran.juz_3', args: {
      'target': '${head?.name ?? 'Surah ${target.$1}'}',
      'target2': '${Mushaf.juzOf(target.$1, target.$2)}'
    });
    final bookmarked = tilawah.isBookmarked(target.$1, target.$2);

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                if (!_focusMode) ...[
                  _MushafHeader(
                    title: title,
                    subtitle:
                        'Juz ${Mushaf.juzOf(target.$1, target.$2)} • Hal. $_page/${Mushaf.totalPages}',
                    focusMode: _focusMode,
                    bookmarked: bookmarked,
                    onBack: () => context.pop(),
                    onFocus: _enterFocusMode,
                    onBookmark: () {
                      final added = ref
                          .read(tilawahProvider.notifier)
                          .toggleBookmark(target.$1, target.$2);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(HudhudSnackBar(
                            content: Text(added
                                ? i18n('quran.ayat_disimpan',
                                    args: {'target': '${target.$2}'})
                                : i18n('quran.ayat_dihapus_dari_tersimpan',
                                    args: {'target': '${target.$2}'}))));
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _MushafProgressStrip(tilawah: tilawah),
                  ),
                  const SizedBox(height: 10),
                ],
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _focusMode
                        ? () => setState(() => _focusMode = false)
                        : null,
                    onDoubleTap: _toggleLandscape,
                    child: PageView.builder(
                      controller: _pager,
                      reverse: true,
                      itemCount: Mushaf.totalPages,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (_, i) => widget.images != null
                          ? _ImageSheet(
                              url: widget.images![i + 1],
                              mode: widget.edition?.name,
                              sequence: widget.sequences?[i + 1],
                              selected: _selected,
                              onAyat: _openAyat,
                            )
                          : _MushafSheet(
                              page: i + 1,
                              selected: _selected,
                              onSelect: _select,
                            ),
                    ),
                  ),
                ),
              ],
            ),
            if (!_focusMode)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: _Controls(
                  page: _page,
                  playing: _playing,
                  onPrev: _page > 1 ? () => _jump(_page - 1) : null,
                  onNext:
                      _page < Mushaf.totalPages ? () => _jump(_page + 1) : null,
                  onPlay: _togglePlay,
                  onTafsir: () =>
                      context.push(tafsirRoute(target.$1, target.$2)),
                  edition: widget.edition,
                  onEdition: widget.onEdition,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Sumber gambar halaman; tes screenshot menggantinya dengan berkas lokal.
@visibleForTesting
ImageProvider Function(String url) mushafImageProvider =
    (url) => CachedNetworkImageProvider(url);

/// Satu gambar halaman mushaf dalam bingkai putih (tetap putih di mode gelap
/// agar PNG mushaf tetap terbaca jelas), bisa diperbesar.
class _ImageSheet extends ConsumerWidget {
  const _ImageSheet({
    required this.url,
    this.mode,
    this.sequence,
    this.selected,
    this.onAyat,
  });

  final String? url;
  final String? mode;
  final int? sequence;
  final (int, int)? selected;
  final void Function(int surah, int ayat)? onAyat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ayahs = (mode != null && sequence != null)
        ? ref
                .watch(quranPageAyahsProvider((mode!, sequence!)))
                .valueOrNull ??
            const <Map<String, dynamic>>[]
        : const <Map<String, dynamic>>[];
    return _sheet(ayahs);
  }

  /// Kotak `[atas, kiri, bawah, kanan]` per seribu -> Rect piksel.
  static Rect? _rect(dynamic box, Size size) {
    if (box is! List || box.length != 4) return null;
    final v = [for (final n in box) (n as num).toDouble()];
    return Rect.fromLTRB(v[1] / 1000 * size.width, v[0] / 1000 * size.height,
        v[3] / 1000 * size.width, v[2] / 1000 * size.height);
  }

  Widget _overlay(List<Map<String, dynamic>> ayahs) => Positioned.fill(
        child: LayoutBuilder(builder: (context, c) {
          final size = Size(c.maxWidth, c.maxHeight);
          final hits = <(Rect, int, int)>[];
          final marks = <Rect>[];
          for (final a in ayahs) {
            final s = (a['surah'] as num?)?.toInt();
            final n = (a['ayah'] as num?)?.toInt();
            final boxes = a['highlight_boxes'];
            if (s == null || n == null || boxes is! List) continue;
            for (final b in boxes) {
              final r = _rect(b, size);
              if (r == null) continue;
              hits.add((r, s, n));
              if (selected == (s, n)) marks.add(r);
            }
          }
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (d) {
              for (final h in hits.reversed) {
                if (h.$1.contains(d.localPosition)) {
                  onAyat?.call(h.$2, h.$3);
                  return;
                }
              }
            },
            child: CustomPaint(
              size: size,
              painter: _AyatMarkPainter(marks),
            ),
          );
        }),
      );

  Widget _sheet(List<Map<String, dynamic>> ayahs) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 150),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: BerandaColors.tertiaryFixedDim, width: 2),
          ),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: HudhudPlay.outline.withValues(alpha: .5), width: 1.5),
            ),
            child: url == null
                ? _ImageMessage(i18n('quran.halaman_belum_tersedia'))
                : InteractiveViewer(
                    minScale: 1,
                    maxScale: 3,
                    child: Stack(children: [
                    Image(
                      image: mushafImageProvider(url!),
                      fit: BoxFit.fitWidth,
                      width: double.infinity,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const AspectRatio(
                              aspectRatio: 0.62,
                              child: Center(child: CircularProgressIndicator()),
                            ),
                      errorBuilder: (_, __, ___) => _ImageMessage(
                          i18n('quran.gambar_halaman_gagal_dimuat_periksa')),
                    ),
                    if (ayahs.isNotEmpty) _overlay(ayahs),
                    ]),
                  ),
          ),
        ),
      );
}

class _AyatMarkPainter extends CustomPainter {
  _AyatMarkPainter(this.rects);
  final List<Rect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x55BD5537);
    for (final r in rects) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(r.inflate(1), const Radius.circular(3)),
          paint);
    }
  }

  @override
  bool shouldRepaint(_AyatMarkPainter old) => old.rects != rects;
}

class _ImageMessage extends StatelessWidget {
  const _ImageMessage(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 0.66,
        child: Center(
          child: Text(text,
              textAlign: TextAlign.center,
              style: ligaLabel(14, const Color(0xFF56423D))),
        ),
      );
}

/// Satu halaman mushaf dalam bingkai.
class _MushafSheet extends ConsumerStatefulWidget {
  const _MushafSheet(
      {required this.page, required this.selected, required this.onSelect});

  final int page;
  final (int, int)? selected;
  final void Function(int surah, int ayat) onSelect;

  @override
  ConsumerState<_MushafSheet> createState() => _MushafSheetState();
}

class _MushafSheetState extends ConsumerState<_MushafSheet> {
  final _recognizers = <TapGestureRecognizer>[];

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final segments = Mushaf.segments(widget.page);
    final readings = [
      for (final s in segments) ref.watch(surahReadingProvider(s.surah)),
    ];
    final failed = readings.any((r) => r.hasError);
    final ready = readings.every((r) => r.valueOrNull != null);
    final tajwid = ref.watch(quranUiSettingsProvider).showTajwid;
    if (tajwid) ref.watch(tajwidHukumProvider);

    final children = <Widget>[];
    if (tajwid) {
      children.add(Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          style: TextButton.styleFrom(
              foregroundColor: BerandaColors.primaryStrong,
              visualDensity: VisualDensity.compact),
          onPressed: () => showTajwidLegendSheet(context),
          icon: const Icon(Icons.palette_outlined, size: 18),
          label: Text(context.t('quran.tajwid_lihat_legenda'),
              style: HudhudPlay.text(13, weight: FontWeight.w800)),
        ),
      ));
    }
    if (failed && !ready) {
      children.add(Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 36, color: HudhudPlay.inkMuted),
            const SizedBox(height: 8),
            Text(i18n('quran.halaman_belum_bisa_dimuat_periksa'),
                textAlign: TextAlign.center,
                style: HudhudPlay.text(14, color: HudhudPlay.inkMuted)),
            const SizedBox(height: 12),
            PlayButton(
              label: i18n('quran.coba_lagi'),
              variant: PlayButtonVariant.secondary,
              onPressed: () {
                for (final s in segments) {
                  ref.invalidate(surahReadingProvider(s.surah));
                }
              },
            ),
          ],
        ),
      ));
    } else if (!ready) {
      children.add(Padding(
        padding: EdgeInsets.all(48),
        child:
            Center(child: CircularProgressIndicator(color: HudhudPlay.primary)),
      ));
    } else {
      for (final (i, seg) in segments.indexed) {
        final d = readings[i].value!;
        if (seg.from == 1) {
          children.add(_SurahBanner(
            number: seg.surah,
            arabic: d.arabic,
            tipe: revelationLabel(d.tipe),
            total: d.verses.length,
          ));
          if (seg.surah != 1 && seg.surah != 9) {
            children.add(Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: arabicStyle(24,
                      height: 1.9, weight: FontWeight.w400, color: _ink)),
            ));
          }
        }
        final remote = tajwid
            ? ref.watch(tajwidSurahProvider(seg.surah)).valueOrNull
            : null;
        final spans = <InlineSpan>[];
        for (var a = seg.from; a <= seg.to && a <= d.verses.length; a++) {
          final v = d.verses[a - 1];
          final on = widget.selected == (seg.surah, a);
          final r = TapGestureRecognizer()
            ..onTap = () => widget.onSelect(seg.surah, a);
          _recognizers.add(r);
          final bg = on ? BerandaColors.tertiaryFixed : null;
          if (tajwid) {
            // Anotasi server dibuat atas teks utuh; dipakai bila panjangnya sama,
            // kalau tidak (teks di-trim) mesin lokal.
            spans.addAll(Tajwid.spans(v.arab.trim(),
                dark: HudhudPlay.dark,
                recognizer: r,
                background: bg,
                remote: remote?[a]));
            spans.add(TextSpan(
                text: ' ', recognizer: r, style: TextStyle(backgroundColor: bg)));
          } else {
            spans.add(TextSpan(
              text: '${v.arab.trim()} ',
              recognizer: r,
              style: TextStyle(backgroundColor: bg),
            ));
          }
          spans.add(TextSpan(
            text: '\u06DD${arabicDigits(a)} ',
            recognizer: r,
            style: TextStyle(
              color: BerandaColors.tertiary,
              backgroundColor: bg,
              fontSize: 19,
            ),
          ));
        }
        children.add(Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text.rich(
            TextSpan(children: spans),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.justify,
            style: arabicStyle(22,
                height: 2.0, weight: FontWeight.w400, color: _ink),
          ),
        ));
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 150),
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: BerandaColors.tertiaryFixedDim, width: 2),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: HudhudPlay.outline.withValues(alpha: .5), width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                const SizedBox(height: 16),
                Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                    decoration: BoxDecoration(
                      color: BerandaColors.tertiaryFixed.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: BerandaColors.tertiaryFixedDim, width: 2),
                    ),
                    child: Text('${widget.page}',
                        style: ligaLabel(14, HudhudPlay.ink)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SurahBanner extends StatelessWidget {
  const _SurahBanner({
    required this.number,
    required this.arabic,
    required this.tipe,
    required this.total,
  });

  final int number;
  final String arabic;
  final String tipe;
  final int total;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: BerandaColors.tertiaryFixed.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: BerandaColors.tertiaryFixedDim, width: 2),
        ),
        child: Row(
          children: [
            Text('$number • $tipe',
                style: ligaLabel(12, BerandaColors.onTertiaryFixed)),
            Expanded(
              // Nama surah mengecil di layar sempit, tidak boleh terpotong.
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('سُورَةُ $arabic',
                      textDirection: TextDirection.rtl,
                      style: arabicStyle(24,
                          height: 1.5, weight: FontWeight.w700, color: _ink)),
                ),
              ),
            ),
            Text(i18n('quran.ayat_4', args: {'total': '$total'}),
                style: ligaLabel(12, BerandaColors.onTertiaryFixed)),
          ],
        ),
      );
}

class _MushafHeader extends StatelessWidget {
  const _MushafHeader({
    required this.title,
    required this.subtitle,
    required this.focusMode,
    required this.bookmarked,
    required this.onBack,
    required this.onFocus,
    required this.onBookmark,
  });

  final String title;
  final String subtitle;
  final bool focusMode;
  final bool bookmarked;
  final VoidCallback onBack;
  final VoidCallback onFocus;
  final VoidCallback onBookmark;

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

  @override
  Widget build(BuildContext context) => Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: HudhudPlay.background.withValues(alpha: .95),
          border: Border(
            bottom: BorderSide(
                color: HudhudPlay.outline.withValues(alpha: .6), width: 2),
          ),
        ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: i18n('common.back'),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onBack,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: _box(),
                  child: Icon(Icons.arrow_back_rounded,
                      size: 18, color: HudhudPlay.ink),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(17,
                          weight: FontWeight.w800,
                          height: 1,
                          letterSpacing: -0.2)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: quranLabel(11, HudhudPlay.inkMuted)),
                ],
              ),
            ),
            Semantics(
              button: true,
              selected: focusMode,
              label: 'Fokus',
              child: GestureDetector(
                onTap: onFocus,
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: _box(
                    bg: focusMode
                        ? BerandaColors.secondaryFixed
                        : HudhudPlay.surface,
                    border: focusMode ? BerandaColors.secondary : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.center_focus_strong_outlined,
                          size: 17,
                          color: focusMode
                              ? BerandaColors.onSecondaryFixedVariant
                              : BerandaColors.secondary),
                      const SizedBox(width: 4),
                      Text('Fokus',
                          style: quranLabel(
                              12,
                              focusMode
                                  ? BerandaColors.onSecondaryFixedVariant
                                  : HudhudPlay.ink)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: bookmarked
                  ? i18n('quran.hapus_tanda_ayat')
                  : i18n('quran.tandai_ayat'),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onBookmark,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: _box(),
                  child: Icon(
                    bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 18,
                    color: bookmarked
                        ? BerandaColors.primary
                        : HudhudPlay.inkMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _MushafProgressStrip extends StatelessWidget {
  const _MushafProgressStrip({required this.tilawah});
  final TilawahState tilawah;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HudhudPlay.outline, width: 2),
        ),
        child: Row(
          children: [
            Text('${tilawah.pagesReadToday}/${tilawah.target} hal.',
                style: quranLabel(11, HudhudPlay.ink)),
            const SizedBox(width: 10),
            Expanded(
              child: PlayProgressBar(
                value: tilawah.targetFraction,
                height: 10,
                track: BerandaColors.surfaceHigh,
                borderColor: HudhudPlay.outline.withValues(alpha: .6),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: BerandaColors.tertiaryFixed,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: BerandaColors.tertiaryFixedDim),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.stars_rounded,
                      size: 13, color: BerandaColors.onTertiaryFixed),
                  const SizedBox(width: 4),
                  Text('+$kTilawahTargetXp XP',
                      style: quranLabel(11, BerandaColors.onTertiaryFixed)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.page,
    required this.playing,
    required this.onPrev,
    required this.onNext,
    required this.onPlay,
    required this.onTafsir,
    this.edition,
    this.onEdition,
  });

  final MushafEdition? edition;
  final ValueChanged<MushafEdition>? onEdition;
  final int page;
  final bool playing;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPlay;
  final VoidCallback onTafsir;

  Widget _stepBtn(IconData icon, VoidCallback? onTap, String label) =>
      Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: BerandaColors.surfaceLow,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: HudhudPlay.outline),
            ),
            child: Icon(icon,
                size: 16,
                color: onTap != null
                    ? HudhudPlay.ink
                    : HudhudPlay.inkMuted.withValues(alpha: .4)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: HudhudPlay.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          top: BorderSide(color: HudhudPlay.outline, width: 2),
          left: BorderSide(color: HudhudPlay.outline, width: 2),
          right: BorderSide(color: HudhudPlay.outline, width: 2),
          bottom: BorderSide(color: HudhudPlay.outline, width: 4),
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1F201A18), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (edition != null && onEdition != null)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: BerandaColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: HudhudPlay.outline.withValues(alpha: .6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final e in const [
                            MushafEdition.madinah,
                            MushafEdition.indonesia,
                          ])
                            GestureDetector(
                              onTap: e == edition ? null : () => onEdition!(e),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: e == edition
                                      ? BerandaColors.primaryStrong
                                      : null,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  e == MushafEdition.madinah
                                      ? i18n('quran.madinah')
                                      : i18n('quran.indonesia'),
                                  style: quranLabel(
                                      11,
                                      e == edition
                                          ? Colors.white
                                          : HudhudPlay.inkMuted),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              _stepBtn(Icons.chevron_left_rounded, onPrev,
                  i18n('quran.halaman_sebelumnya')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('$page / ${Mushaf.totalPages}',
                    style: quranLabel(12, HudhudPlay.ink)),
              ),
              _stepBtn(Icons.chevron_right_rounded, onNext,
                  i18n('quran.halaman_berikutnya')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PlayButton(
                  label: playing
                      ? i18n('quran.jeda_audio_2')
                      : i18n('quran.putar_audio_2'),
                  uppercase: false,
                  height: 44,
                  padding: 8,
                  gap: 6,
                  fillColor: BerandaColors.primaryStrong,
                  edgeColor: const Color(0xFF6E2A15),
                  leading: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 18),
                  onPressed: onPlay,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PlayButton(
                  label: i18n('quran.tafsir'),
                  uppercase: false,
                  height: 44,
                  padding: 8,
                  gap: 6,
                  variant: PlayButtonVariant.secondary,
                  leading: Icon(Icons.menu_book_outlined,
                      color: BerandaColors.secondary, size: 18),
                  onPressed: onTafsir,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
