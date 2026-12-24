import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/quran/tajwid.dart';
import 'package:masjid_app/pages/quran/component/tajwid_legend.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/quran_settings_providers.dart';
import 'package:masjid_app/providers/tajwid_providers.dart';
import 'package:masjid_app/providers/quran_ui_settings_provider.dart';

/// Preferensi Al-Qur'an, mengikuti layar Stitch "Preferensi Al-Qur'an - Hudhud".
class AlquranPengaturanPage extends ConsumerStatefulWidget {
  const AlquranPengaturanPage({super.key});

  @override
  ConsumerState<AlquranPengaturanPage> createState() =>
      _AlquranPengaturanPageState();
}

class _AlquranPengaturanPageState extends ConsumerState<AlquranPengaturanPage> {
  bool _saved = false;

  void _save() async {
    setState(() => _saved = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _saved = false);
  }

  static const List<Map<String, String>> _qoriList = [
    {'id': 'ar.alafasy', 'name': 'Mishari Rashid'},
    {'id': 'ar.abdurrahmaansudais', 'name': 'As-Sudais'},
    {'id': 'ar.shaatree', 'name': 'Abu Bakr Ash-Shatri'},
    {'id': 'ar.saoodshuraym', 'name': 'Sa\'ud Ash-Shuraim'},
  ];

  void _showQoriPicker(BuildContext context, WidgetRef ref, String currentId) {
    final t = context.hudhud;
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.radiusMd)),
      ),
      backgroundColor: t.surface,
      builder: (bottomSheetContext) {
        return Padding(
          padding:
              EdgeInsets.fromLTRB(t.spaceLg, t.spaceLg, t.spaceLg, t.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: t.spaceMd),
              Text(
                i18n('quran.pilih_qori_murottal'),
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: t.charcoal),
              ),
              SizedBox(height: t.spaceSm),
              ..._qoriList.map((qori) {
                final isSelected = qori['id'] == currentId;
                return ListTile(
                  minTileHeight: t.controlHeight,
                  title: Text(
                    qori['name']!,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.normal,
                      color: isSelected ? t.terracottaDark : t.charcoal,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(LucideIcons.circleCheck, color: t.terracotta)
                      : null,
                  onTap: () {
                    ref
                        .read(quranUiSettingsProvider.notifier)
                        .setQori(qori['id']!);
                    Navigator.of(bottomSheetContext).pop();
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(quranUiSettingsProvider);
    if (ui.showTajwid) ref.watch(tajwidHukumProvider);
    final notifier = ref.read(quranUiSettingsProvider.notifier);
    final qoriName = _qoriList.firstWhere(
      (q) => q['id'] == ui.selectedQori,
      orElse: () => {'id': 'ar.alafasy', 'name': i18n('quran.mishari_rashid')},
    )['name']!;
    const edgePrimary = Color(0xFF80290E);

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: ref.watch(quranDownloadProvider).isLoadingList
          ? Center(child: CircularProgressIndicator(color: HC.primaryStrong))
          : Column(children: [
              _header(context),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                      16, 20, 16, 40 + MediaQuery.paddingOf(context).bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionTitle(
                        icon: Icons.text_fields,
                        fill: HC.primaryStrong,
                        edge: edgePrimary,
                        fg: Colors.white,
                        title: i18n('quran.tampilan_tipografi'),
                        subtitle: context.t('quran.pref_typo_sub'),
                      ),
                      const SizedBox(height: 12),
                      _typographyCard(ui, notifier),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        icon: Icons.headphones,
                        fill: HC.tertiaryFixedDim,
                        edge: HC.tertiary,
                        fg: HC.onTertiaryFixed,
                        title: i18n('quran.umum_audio'),
                        subtitle: i18n('quran.pilihan_qori_dan_audio_murottal'),
                      ),
                      const SizedBox(height: 12),
                      _qoriCard(context, ui.selectedQori, qoriName),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        icon: Icons.menu_book,
                        fill: HC.secondaryStrong,
                        edge: HC.secondaryEdgeStrong,
                        fg: Colors.white,
                        title: i18n('quran.quran_media'),
                        subtitle:
                            i18n('quran.unduh_data_untuk_penggunaan_tanpa'),
                        trailing: HPill(
                            text: context.t('quran.pref_offline'),
                            bg: HC.secondaryFixedDim.withValues(alpha: .55),
                            fg: HC.onSecondaryFixedVariant,
                            size: 11),
                      ),
                      const SizedBox(height: 12),
                      _mediaActive(context),
                      const SizedBox(height: 10),
                      _mediaDownload(
                        icon: Icons.palette,
                        fill: HC.primaryFixed,
                        edge: HC.primaryFixedDim,
                        fg: HC.primary,
                        title: i18n('quran.mushaf_indonesia_tajwid'),
                        desc: context.t('quran.pref_tajwid_desc'),
                        label: i18n('quran.unduh_mushaf_tajwid'),
                        kind: 'tajwid',
                      ),
                      const SizedBox(height: 10),
                      _mediaDownload(
                        icon: Icons.auto_stories,
                        fill: HC.tertiaryFixed,
                        edge: HC.tertiaryFixedDim,
                        fg: HC.onTertiaryFixed,
                        title: i18n('quran.mushaf_madinah'),
                        desc: context.t('quran.pref_madinah_desc'),
                        label: i18n('quran.unduh_mushaf_madinah'),
                        kind: 'madinah',
                      ),
                      const SizedBox(height: 8),
                      PlayButton(
                        label: _saved
                            ? context.t('quran.pref_saved')
                            : context.t('quran.pref_save'),
                        fillColor:
                            _saved ? HC.secondaryStrong : HC.primaryStrong,
                        edgeColor:
                            _saved ? HC.secondaryEdgeStrong : edgePrimary,
                        height: 52,
                        uppercase: false,
                        leading: const Icon(Icons.check_circle,
                            color: Colors.white, size: 20),
                        gap: 8,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _header(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            16, MediaQuery.paddingOf(context).top + 12, 16, 12),
        decoration: BoxDecoration(
          color: HudhudPlay.background,
          border: Border(
              bottom: BorderSide(
                  color: HudhudPlay.outline.withValues(alpha: .6), width: 2)),
        ),
        child: Row(children: [
          Semantics(
            button: true,
            label: i18n('quran.kembali'),
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 40,
                height: 40,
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
                child: Icon(Icons.arrow_back, color: HudhudPlay.ink, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i18n('quran.pengaturan_al_qur_an'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(20,
                        weight: FontWeight.w800, height: 28 / 20)),
                Text(context.t('quran.pref_subtitle'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(11,
                        weight: FontWeight.w600,
                        color: HudhudPlay.inkMuted,
                        height: 14 / 11)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          HPill(
            text: context.t('quran.pref_badge'),
            icon: Icons.auto_awesome,
            bg: HC.tertiaryFixed,
            fg: HC.tertiary,
            size: 11,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            border: HC.tertiary.withValues(alpha: .3),
          ),
        ]),
      );

  Widget _tile(IconData icon, Color fill, Color edge, Color fg,
          {double size = 36, double iconSize = 20, double radius = 12}) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(radius),
          border: Border(bottom: BorderSide(color: edge, width: 4)),
        ),
        child: Icon(icon, size: iconSize, color: fg),
      );

  Widget _sectionTitle({
    required IconData icon,
    required Color fill,
    required Color edge,
    required Color fg,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) =>
      Row(children: [
        _tile(icon, fill, edge, fg),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w800, height: 20 / 14)),
              Text(subtitle,
                  style: HudhudPlay.text(11,
                      color: HudhudPlay.inkMuted, height: 14 / 11)),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing],
      ]);

  static const _previewAyat = 'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ';

  Widget _typographyCard(QuranUiSettings ui, QuranUiSettingsNotifier n) {
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: HC.surfaceLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                          color: HC.primaryFixed,
                          borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: HC.primaryStrong,
                                shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(context.t('quran.pref_preview'),
                            style: hLabel(11, HC.onPrimaryFixedVariant,
                                weight: FontWeight.w800)),
                      ]),
                    ),
                    HPill(
                        text: context.t('quran.pref_preview_ref'),
                        bg: HC.tertiaryFixed,
                        fg: HC.tertiary,
                        size: 11,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 2)),
                  ],
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                      children: ui.showTajwid
                          ? Tajwid.spans(_previewAyat, dark: HudhudPlay.dark)
                          : [const TextSpan(text: _previewAyat)]),
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'LPMQ',
                    fontSize: ui.arabicFontSize,
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                    color: HudhudPlay.ink,
                  ),
                ),
                if (ui.showLatin || ui.showTranslation) ...[
                  const SizedBox(height: 10),
                  Divider(
                      height: 1,
                      color: HudhudPlay.outline.withValues(alpha: .6)),
                  const SizedBox(height: 10),
                ],
                if (ui.showLatin)
                  Text(i18n('quran.bismill_hir_ra_m_nir'),
                      style: HudhudPlay.text(14,
                              weight: FontWeight.w800,
                              color: HC.primary,
                              height: 20 / 14)
                          .copyWith(fontStyle: FontStyle.italic)),
                if (ui.showLatin && ui.showTranslation)
                  const SizedBox(height: 4),
                if (ui.showTranslation)
                  Text(i18n('quran.dengan_nama_allah_yang_maha'),
                      style: HudhudPlay.text(ui.translationFontSize,
                          weight: FontWeight.w500, color: HudhudPlay.inkMuted)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sliderRow(
              i18n('quran.ukuran_huruf_arab_2'),
              '${ui.arabicFontSize.round()} px',
              HC.primaryFixed,
              HC.onPrimaryFixedVariant,
              HC.primaryStrong,
              ui.arabicFontSize,
              18,
              36,
              18,
              n.updateArabicFontSize),
          const SizedBox(height: 8),
          _sliderRow(
              i18n('quran.ukuran_teks_terjemahan'),
              '${ui.translationFontSize.round()} px',
              HC.secondaryFixed,
              HC.onSecondaryFixedVariant,
              HC.secondaryStrong,
              ui.translationFontSize,
              11,
              20,
              9,
              n.updateTranslationFontSize),
          const SizedBox(height: 8),
          Divider(height: 1, color: HudhudPlay.outline.withValues(alpha: .6)),
          const SizedBox(height: 16),
          _toggleRow(i18n('quran.tampilkan_transliterasi_latin'), ui.showLatin,
              n.toggleLatin),
          const SizedBox(height: 16),
          _toggleRow(i18n('quran.tampilkan_terjemahan_2'), ui.showTranslation,
              n.toggleTranslation),
          const SizedBox(height: 16),
          _toggleRow(context.t('quran.tajwid_berwarna'), ui.showTajwid,
              n.toggleTajwid),
          if (ui.showTajwid)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                    foregroundColor: HC.primaryStrong,
                    padding: const EdgeInsets.only(top: 8)),
                onPressed: () => showTajwidLegendSheet(context),
                icon: const Icon(Icons.palette_outlined, size: 18),
                label: Text(context.t('quran.tajwid_lihat_legenda'),
                    style: HudhudPlay.text(14, weight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sliderRow(
      String label,
      String value,
      Color pillBg,
      Color pillFg,
      Color accent,
      double v,
      double min,
      double max,
      int div,
      ValueChanged<double> onChanged) {
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label,
            style:
                HudhudPlay.text(14, weight: FontWeight.w800, height: 20 / 14)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
              color: pillBg, borderRadius: BorderRadius.circular(999)),
          child: Text(value,
              style: hLabel(12, pillFg, weight: FontWeight.w800).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      ]),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          activeTrackColor: accent,
          inactiveTrackColor: HudhudPlay.outline.withValues(alpha: .6),
          thumbColor: accent,
          overlayColor: accent.withValues(alpha: .12),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
        ),
        child: Slider(
            value: v.clamp(min, max),
            min: min,
            max: max,
            divisions: div,
            onChanged: onChanged),
      ),
    ]);
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool> onChanged) =>
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: HC.surfaceLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: HudhudPlay.outline.withValues(alpha: .7)),
        ),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w700, height: 20 / 14))),
          _toggle(value, onChanged, label),
        ]),
      );

  Widget _toggle(bool on, ValueChanged<bool> onChanged, String label) =>
      Semantics(
        toggled: on,
        label: label,
        button: true,
        child: GestureDetector(
          onTap: () => onChanged(!on),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 48,
            height: 28,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: on ? HC.primaryStrong : HC.surfaceHigh,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: on ? const Color(0xFF80290E) : HudhudPlay.outline,
                  width: 2),
            ),
            child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                    color: on ? Colors.white : HudhudPlay.surface,
                    shape: BoxShape.circle)),
          ),
        ),
      );

  Widget _qoriCard(BuildContext context, String currentId, String name) =>
      PlayCard(
        child: Row(children: [
          _tile(Icons.record_voice_over, HC.tertiaryFixed, HC.tertiaryFixedDim,
              HC.onTertiaryFixed,
              size: 44, iconSize: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i18n('quran.qori_murottal'),
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w800, height: 20 / 14)),
                Text(i18n('quran.pelafal_audio_saat_memutar_ayat'),
                    style: HudhudPlay.text(11,
                        color: HudhudPlay.inkMuted, height: 14 / 11)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => _showQoriPicker(context, ref, currentId),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 10, 6),
              decoration: BoxDecoration(
                color: HC.primaryFixed,
                borderRadius: BorderRadius.circular(12),
                border: Border(
                  top: BorderSide(
                      color: HC.primary.withValues(alpha: .4), width: 2),
                  left: BorderSide(
                      color: HC.primary.withValues(alpha: .4), width: 2),
                  right: BorderSide(
                      color: HC.primary.withValues(alpha: .4), width: 2),
                  bottom: BorderSide(
                      color: HC.primary.withValues(alpha: .4), width: 4),
                ),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * .3),
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hLabel(12, HC.onPrimaryFixedVariant,
                          weight: FontWeight.w800)),
                ),
                const SizedBox(width: 4),
                Icon(Icons.expand_more,
                    size: 18, color: HC.onPrimaryFixedVariant),
              ]),
            ),
          ),
        ]),
      );

  Widget _mediaActive(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HC.secondaryFixed.withValues(alpha: .25),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HC.secondaryStrong, width: 2),
        ),
        child: Row(children: [
          _tile(Icons.menu_book, HC.secondaryFixed,
              HC.secondary.withValues(alpha: .4), HC.onSecondaryFixedVariant,
              size: 44, iconSize: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i18n('quran.mushaf_standar_indonesia'),
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w800, height: 20 / 14)),
                Row(children: [
                  Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                          color: HC.secondary, shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(context.t('quran.pref_active_saved'),
                        style: hLabel(11, HC.secondary)),
                  ),
                ]),
              ],
            ),
          ),
          _tile(Icons.check, HC.secondaryStrong, HC.secondaryEdgeStrong,
              Colors.white),
        ]),
      );

  Widget _mediaDownload({
    required IconData icon,
    required Color fill,
    required Color edge,
    required Color fg,
    required String title,
    required String desc,
    required String label,
    required String kind,
  }) =>
      PlayCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          _tile(icon, fill, edge, fg, size: 44, iconSize: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w800, height: 20 / 14)),
                Text(desc,
                    style: HudhudPlay.text(11,
                        color: HudhudPlay.inkMuted, height: 14 / 11)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: label,
            child: GestureDetector(
              onTap: () {
                _showPopup(context);
                ref.read(quranDownloadProvider.notifier).downloadFile(kind);
              },
              child: _tile(Icons.download, HC.primaryStrong,
                  const Color(0xFF80290E), Colors.white,
                  size: 40),
            ),
          ),
        ]),
      );

  void _showPopup(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, consumerRef, _) {
          final state = consumerRef.watch(quranDownloadProvider);
          final t = dialogContext.hudhud;
          return AlertDialog(
            backgroundColor: t.surface,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(t.radiusMd)),
            title: Text(i18n('quran.mengunduh_mushaf'),
                style:
                    TextStyle(color: t.charcoal, fontWeight: FontWeight.w700)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  borderRadius: BorderRadius.circular(t.radiusSm),
                  color: t.terracotta,
                  backgroundColor: t.outline,
                  value: state.progresDownload,
                ),
                SizedBox(height: t.spaceSm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${state.totalTerDownload}/604',
                        style: TextStyle(color: t.muted)),
                    Text('${state.persenDownload}%',
                        style: TextStyle(
                            color: t.charcoal, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (state.paused) {
                    consumerRef
                        .read(quranDownloadProvider.notifier)
                        .resumeDownload();
                  } else {
                    consumerRef
                        .read(quranDownloadProvider.notifier)
                        .pauseDownload();
                  }
                },
                child: Text(
                    state.paused ? i18n('quran.lanjutkan') : i18n('quran.jeda'),
                    style: TextStyle(color: t.terracottaDark)),
              ),
            ],
          );
        },
      ),
    );
  }
}
