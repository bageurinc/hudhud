import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/providers/notifikasi_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class NotifikasiPage extends ConsumerWidget {
  const NotifikasiPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.hudhud;
    final listAsync = ref.watch(notifikasiListProvider);

    return Scaffold(
      backgroundColor: t.sand,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: HudhudPlay.background,
                border: Border(
                    bottom: BorderSide(
                        color: HudhudPlay.outline.withValues(alpha: 0.6),
                        width: 2)),
              ),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: i18n('common.back'),
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: HudhudPlay.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border(
                            top:
                                BorderSide(color: HudhudPlay.outline, width: 2),
                            left:
                                BorderSide(color: HudhudPlay.outline, width: 2),
                            right:
                                BorderSide(color: HudhudPlay.outline, width: 2),
                            bottom:
                                BorderSide(color: HudhudPlay.outline, width: 4),
                          ),
                        ),
                        child: Icon(Icons.arrow_back,
                            size: 20, color: HudhudPlay.ink),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(i18n('lainnya.notifikasi'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HudhudPlay.text(20,
                              weight: FontWeight.w800,
                              color: HudhudPlay.ink,
                              height: 28 / 20)),
                      if (listAsync.valueOrNull?.isEmpty == true)
                        Text(i18n('lainnya.semua_sudah_terbaca'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HudhudPlay.text(11,
                                weight: FontWeight.w600,
                                color: HudhudPlay.inkMuted,
                                height: 14 / 11)),
                    ],
                  )),
                ],
              ),
            ),
            Expanded(
                child: listAsync.when(
              data: (list) => list.isEmpty
                  ? _emptyState(context)
                  : ListView.separated(
                      padding: EdgeInsets.all(t.spaceLg),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => SizedBox(height: t.spaceSm),
                      itemBuilder: (context, index) {
                        final item = list[index] as Map<String, dynamic>;
                        final type = item['jenis_notifikasi']?.toString() ?? '';
                        final createdAt = DateTime.tryParse(
                            item['createdAt']?.toString() ?? '');
                        final dateLabel = createdAt == null
                            ? ''
                            : DateFormat('HH:mm, d MMM yyyy', 'id_ID')
                                .format(createdAt);
                        return _NotificationTile(
                          title: item['judul']?.toString() ??
                              i18n('lainnya.notifikasi'),
                          category: type,
                          dateLabel: dateLabel,
                          onTap: type == 'transaksi'
                              ? () => context.push(
                                    AppRoutes.notifikasiDetail.replaceFirst(
                                      ':id',
                                      item['id'].toString(),
                                    ),
                                  )
                              : null,
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: EdgeInsets.all(t.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.wifiOff, size: 36, color: t.danger),
                      SizedBox(height: t.spaceMd),
                      Text(
                        i18n('lainnya.gagal_memuat_notifikasi_2'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: t.spaceSm),
                      Text(
                        i18n('lainnya.periksa_koneksi_lalu_coba_kembali'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: t.muted),
                      ),
                      SizedBox(height: t.spaceMd),
                      FilledButton.icon(
                        onPressed: () => ref.invalidate(notifikasiListProvider),
                        icon: const Icon(LucideIcons.refreshCw, size: 18),
                        label: Text(i18n('lainnya.coba_lagi')),
                      ),
                    ],
                  ),
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final t = context.hudhud;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? t.terracottaDark : const Color(0xFF9D3E21);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              minHeight:
                  (constraints.maxHeight - 48).clamp(0, double.infinity)),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 384),
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: t.surface,
                border: Border.all(color: t.outline, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: isDark
                          ? t.terracotta.withValues(alpha: 0.25)
                          : const Color(0xFFFFDBD1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border(
                          bottom: BorderSide(
                              color: isDark
                                  ? t.terracotta
                                  : const Color(0xFFFFB5A0),
                              width: 4)),
                    ),
                    child:
                        Icon(Icons.notifications_off, size: 38, color: accent),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    i18n('lainnya.belum_ada_notifikasi'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800, color: t.charcoal),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    i18n('lainnya.pengingat_dan_pencapaian_notifikasi'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: t.muted),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.go(AppRoutes.home),
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark ? t.terracotta : accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 14),
                      ),
                      icon: const Icon(Icons.home, size: 18),
                      label: Text(i18n('lainnya.kembali_ke_beranda')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.title,
    required this.category,
    required this.dateLabel,
    required this.onTap,
  });

  final String title;
  final String category;
  final String dateLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.hudhud;
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(t.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusMd),
        child: Container(
          constraints: BoxConstraints(minHeight: t.controlHeight),
          padding: EdgeInsets.all(t.spaceMd),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(t.radiusMd),
            border: Border.all(color: t.outline),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.sand,
                  borderRadius: BorderRadius.circular(t.radiusSm),
                ),
                child: Icon(
                  category == 'transaksi'
                      ? LucideIcons.receiptText
                      : LucideIcons.bell,
                  size: 18,
                  color: t.terracotta,
                ),
              ),
              SizedBox(width: t.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
                    if (category.isNotEmpty) ...[
                      SizedBox(height: t.spaceXs),
                      Text(
                        category,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: t.muted),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: t.spaceSm),
              if (dateLabel.isNotEmpty)
                Text(
                  dateLabel,
                  textAlign: TextAlign.end,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: t.muted),
                ),
              if (onTap != null) ...[
                SizedBox(width: t.spaceXs),
                Icon(LucideIcons.chevronRight, size: 18, color: t.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
