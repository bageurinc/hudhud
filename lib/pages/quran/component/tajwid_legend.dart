import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/quran/tajwid.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/providers/tajwid_providers.dart';

/// Lembar legenda warna tajwid: satu baris per hukum dengan contoh hurufnya.
Future<void> showTajwidLegendSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HudhudPlay.background,
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const TajwidLegendSheet(),
    );

class TajwidLegendSheet extends ConsumerWidget {
  const TajwidLegendSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tajwidHukumProvider); // warna dan teks legenda dari CMS
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.t('quran.tajwid_legenda'),
                style: HudhudPlay.text(18, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(context.t('quran.tajwid_legenda_sub'),
                style: quranLabel(13, HudhudPlay.inkMuted,
                    weight: FontWeight.w500)),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final r in Tajwid.visibleRules) TajwidLegendRow(rule: r),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                    child: Text(context.t('quran.tajwid_catatan'),
                        style: quranLabel(12, HudhudPlay.inkMuted,
                            weight: FontWeight.w500)),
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

class TajwidLegendRow extends StatelessWidget {
  const TajwidLegendRow({super.key, required this.rule});
  final TajwidRule rule;

  @override
  Widget build(BuildContext context) {
    final color = rule.color(HudhudPlay.dark);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.only(top: 3, right: 12),
          decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                  color: color.withValues(alpha: .35), width: 3)),
        ),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rule.title,
                    style: quranLabel(14, HudhudPlay.ink,
                        weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(rule.desc,
                    style: quranLabel(12, HudhudPlay.inkMuted,
                        weight: FontWeight.w500)),
              ]),
        ),
      ]),
    );
  }
}
