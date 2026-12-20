import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/core/quran/mushaf.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tafsir_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// XP sekali per ayat saat tafsirnya ditandai sudah dipelajari.
const int kTafsirXp = 5;

String tafsirRoute(int surah, int ayat) => AppRoutes.quranTafsir
    .replaceFirst(':surah', '$surah')
    .replaceFirst(':ayah', '$ayat');

/// Tafsir per ayat (Stitch "Hudhud - Tafsir").
class TafsirPage extends ConsumerStatefulWidget {
  const TafsirPage({super.key, required this.surah, required this.ayat});

  final int surah;
  final int ayat;

  @override
  ConsumerState<TafsirPage> createState() => _TafsirPageState();
}

class _TafsirPageState extends ConsumerState<TafsirPage> {
  late int _ayat = widget.ayat;
  int _source = 0;
  bool _expanded = false;

  static String _doneKey(int s, int a) => 'hh_tafsir_done_$s:$a';
  bool get _done =>
      PreferencesService.getBool(_doneKey(widget.surah, _ayat)) ?? false;

  void _go(int ayat) {
    HapticFeedback.selectionClick();
    setState(() {
      _ayat = ayat;
      _expanded = false;
    });
  }

  void _markDone() {
    if (_done) return;
    HapticFeedback.mediumImpact();
    PreferencesService.setBool(_doneKey(widget.surah, _ayat), true);
    ref.read(dailyProgressProvider.notifier).addBonusXp(kTafsirXp);
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(HudhudSnackBar(
          content: Text(i18n('quran.alhamdulillah_xp_tafsir_ditandai_sudah',
              args: {'kTafsirXp': '$kTafsirXp'}))));
  }

  @override
  Widget build(BuildContext context) {
    final reading = ref.watch(surahReadingProvider(widget.surah));
    final tafsir = ref.watch(tafsirProvider((widget.surah, _ayat)));
    final tilawah = ref.watch(tilawahProvider);
    final d = reading.valueOrNull;
    final total = d?.verses.length ?? Mushaf.verseCount(widget.surah);
    final name =
        d?.name ?? i18n('quran.surah_2', args: {'surah': '${widget.surah}'});
    final ayat =
        (d != null && _ayat <= d.verses.length) ? d.verses[_ayat - 1] : null;
    final bookmarked = tilawah.isBookmarked(widget.surah, _ayat);
    final entries = tafsir.valueOrNull ?? const <TafsirEntry>[];
    final entry =
        entries.isEmpty ? null : entries[_source.clamp(0, entries.length - 1)];

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: BerandaColors.surfaceLow,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  LigaBackButton(onPressed: () => context.pop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        i18n('quran.tafsir_2',
                            args: {'v': '$name', '_ayat': '$_ayat'}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HudhudPlay.text(18,
                            weight: FontWeight.w800, height: 24 / 18)),
                  ),
                  _CircleIcon(
                    icon: Icons.share_outlined,
                    label: i18n('quran.bagikan_tafsir'),
                    onTap: ayat == null
                        ? null
                        : () => WorshipShareHelper.share(
                              text: i18n('quran.qs_dibagikan_dari_hudhud_2',
                                  args: {
                                    'arab': '${ayat.arab}',
                                    'arti': '${ayat.arti}',
                                    'v': '$name',
                                    '_ayat': '$_ayat',
                                    'n':
                                        '${entry == null ? '' : '${entry.name}:\n${entry.paragraphs.take(2).join('\n\n')}\n\n'}'
                                  }),
                            ),
                  ),
                  const SizedBox(width: 8),
                  _CircleIcon(
                    icon: bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    label: bookmarked
                        ? i18n('quran.hapus_dari_tersimpan')
                        : i18n('quran.simpan_ayat_2'),
                    color: bookmarked ? BerandaColors.primary : null,
                    onTap: () => ref
                        .read(tilawahProvider.notifier)
                        .toggleBookmark(widget.surah, _ayat),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  _AyatCard(surahName: name, ayat: ayat),
                  const SizedBox(height: 16),
                  if (entries.isNotEmpty) ...[
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        children: [
                          for (final (i, e) in entries.indexed)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _SourceChip(
                                label: e.name.replaceFirst('Tafsir ', ''),
                                selected: i == _source,
                                onTap: () => setState(() => _source = i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  tafsir.when(
                    data: (_) => entry == null
                        ? _Message(
                            icon: Icons.menu_book_outlined,
                            text: i18n('quran.tafsir_ayat_ini_belum_tersedia'))
                        : _TafsirCard(
                            entry: entry,
                            expanded: _expanded,
                            onExpand: () => setState(() => _expanded = true),
                          ),
                    loading: () => PlayCard(
                      padding: EdgeInsets.all(40),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: HudhudPlay.primary)),
                    ),
                    error: (_, __) => _Message(
                      icon: Icons.cloud_off_outlined,
                      text: i18n('quran.tafsir_belum_bisa_dimuat_periksa'),
                      onRetry: () =>
                          ref.invalidate(tafsirProvider((widget.surah, _ayat))),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: HudhudPlay.surface,
                border: Border(
                    top: BorderSide(color: HudhudPlay.outline, width: 2)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  _NavButton(
                    label:
                        i18n('quran.ayat_8', args: {'_ayat': '${_ayat - 1}'}),
                    onTap: _ayat > 1 ? () => _go(_ayat - 1) : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PlayButton(
                      label: _done
                          ? i18n('quran.sudah_dipelajari')
                          : i18n('quran.sudah_dipelajari_xp',
                              args: {'kTafsirXp': '$kTafsirXp'}),
                      height: 52,
                      padding: 10,
                      labelSize: 12,
                      maxLines: 2,
                      fillColor: BerandaColors.secondaryStrong,
                      edgeColor: const Color(0xFF00473E),
                      onPressed: entry == null || _done ? null : _markDone,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _NavButton(
                    label:
                        i18n('quran.ayat_9', args: {'_ayat': '${_ayat + 1}'}),
                    onTap: _ayat < total ? () => _go(_ayat + 1) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AyatCard extends StatelessWidget {
  const _AyatCard({required this.surahName, required this.ayat});

  final String surahName;
  final AyatModel? ayat;

  @override
  Widget build(BuildContext context) {
    final a = ayat;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEDE8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BerandaColors.primaryFixedDim, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.stars_outlined,
                  color: BerandaColors.primary, size: 28),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(
                  color: HudhudPlay.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: BerandaColors.primaryFixedDim),
                ),
                child: Text(
                    i18n('quran.qs_6', args: {'surahName': '$surahName'}),
                    style: ligaLabel(12, BerandaColors.primary)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (a == null)
            Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                  child: CircularProgressIndicator(color: HudhudPlay.primary)),
            )
          else ...[
            Text(a.arab,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: arabicStyle(30,
                    height: 2.0,
                    weight: FontWeight.w400,
                    color: const Color(0xFF2B1A14))),
            if (a.latin.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(a.latin,
                  style: HudhudPlay.text(14,
                          color: BerandaColors.primary, height: 20 / 14)
                      .copyWith(
                          fontStyle: FontStyle.italic,
                          fontFamilyFallback: const ['Roboto'])),
            ],
            const SizedBox(height: 8),
            Text(a.arti,
                style: HudhudPlay.text(14, height: 22 / 14)
                    .copyWith(fontFamilyFallback: const ['Roboto'])),
          ],
        ],
      ),
    );
  }
}

class _TafsirCard extends StatelessWidget {
  const _TafsirCard(
      {required this.entry, required this.expanded, required this.onExpand});

  final TafsirEntry entry;
  final bool expanded;
  final VoidCallback onExpand;

  /// Tafsir tahlili bisa sangat panjang: tampilkan ringkas dulu.
  static const _previewChars = 900;

  @override
  Widget build(BuildContext context) {
    final paras = entry.paragraphs;
    final shown = <String>[];
    var chars = 0;
    for (final p in paras) {
      if (!expanded && shown.isNotEmpty && chars + p.length > _previewChars) {
        break;
      }
      shown.add(p);
      chars += p.length;
    }
    final truncated = shown.length < paras.length;
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(entry.name,
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w700, height: 24 / 18)),
              ),
              if (entry.kind.isNotEmpty)
                LigaPill(
                  text: entry.kind,
                  bg: BerandaColors.surfaceHigh,
                  fg: HudhudPlay.inkMuted,
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final p in shown) ...[
            Text(p,
                style: HudhudPlay.text(16, height: 26 / 16)
                    .copyWith(fontFamilyFallback: const ['Roboto'])),
            const SizedBox(height: 12),
          ],
          if (truncated)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onExpand,
                icon:
                    Icon(Icons.expand_more, color: BerandaColors.primary),
                label: Text(i18n('quran.baca_selengkapnya'),
                    style: ligaLabel(14, BerandaColors.primary)),
              ),
            ),
          if (entry.publisher.isNotEmpty)
            Text(
                i18n('quran.sumber', args: {'publisher': '${entry.publisher}'}),
                style: HudhudPlay.text(12, color: HudhudPlay.hint)),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 36, color: HudhudPlay.inkMuted),
            const SizedBox(height: 8),
            Text(text,
                textAlign: TextAlign.center,
                style: HudhudPlay.text(14, color: HudhudPlay.inkMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              PlayButton(
                label: i18n('quran.coba_lagi'),
                variant: PlayButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      );
}

class _SourceChip extends StatelessWidget {
  const _SourceChip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.only(bottom: selected ? 3 : 0),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF7A2E17) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Container(
            height: selected ? 33 : 36,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? BerandaColors.primaryStrong : HudhudPlay.surface,
              borderRadius: BorderRadius.circular(999),
              border: selected
                  ? null
                  : Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Text(label,
                style: ligaLabel(14, selected ? Colors.white : HudhudPlay.ink,
                    weight: FontWeight.w700)),
          ),
        ),
      );
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon(
      {required this.icon, required this.label, this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: HudhudPlay.surface,
              shape: BoxShape.circle,
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Icon(icon, size: 20, color: color ?? HudhudPlay.ink),
          ),
        ),
      );
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: PlayButton(
          label: label,
          uppercase: false,
          height: 44,
          padding: 14,
          labelSize: 12,
          labelWeight: FontWeight.w700,
          variant: PlayButtonVariant.secondary,
          onPressed: onTap,
        ),
      );
}
