import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class HaditsLastReadCard extends ConsumerWidget {
  const HaditsLastReadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.hudhud;
    final entries = ref.watch(haditsBookmarkProvider);
    final bookmark = entries.isEmpty ? null : entries.first;
    final hasBookmark = bookmark != null && bookmark.isValid;

    final title = hasBookmark
        ? bookmark.longNama
        : i18n('hadits.hadits_arba_in_an_nawawiyah');
    final detail = hasBookmark
        ? i18n('hadits.hadits_no', args: {
            'noHdt': '${bookmark.noHdt}',
            'babIndonesia':
                '${(bookmark.babIndonesia ?? '').isNotEmpty ? ' • ${bookmark.babIndonesia}' : ''}'
          })
        : i18n('hadits.mulai_pelajari_42_hadits_pokok');

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.outline),
      ),
      padding: EdgeInsets.all(t.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.bookmarkCheck,
                    size: 16,
                    color: t.terracotta,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    hasBookmark
                        ? i18n('hadits.terakhir_dibaca')
                        : i18n('hadits.rekomendasi_baca'),
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: t.terracotta,
                    ),
                  ),
                ],
              ),
              if (hasBookmark)
                IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(LucideIcons.trash2, size: 16, color: t.muted),
                  tooltip: i18n('hadits.hapus_riwayat'),
                  onPressed: () {
                    ref.read(haditsBookmarkProvider.notifier).clearAll();
                    HudhudToast.showToast(
                      msg: i18n('hadits.riwayat_dibaca_dibersihkan'),
                      backgroundColor: const Color(0xFFD06A4C),
                      textColor: Colors.white,
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: t.charcoal,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 13,
              color: t.muted,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => context.push(
              hasBookmark
                  ? '${AppRoutes.haditsListRoute.replaceFirst(':id', bookmark.namaTabel)}?mulai=${bookmark.noHdt}'
                  : AppRoutes.haditsListRoute.replaceFirst(':id', 'arbain'),
            ),
            style: FilledButton.styleFrom(
              minimumSize: Size(double.infinity, t.controlHeight),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(t.radiusMd),
              ),
            ),
            icon: const Icon(LucideIcons.arrowRight, size: 16),
            label: Text(hasBookmark
                ? i18n('hadits.lanjutkan_baca')
                : i18n('hadits.mulai_baca')),
          ),
        ],
      ),
    );
  }
}
