import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Header halaman dalam (bukan tab): tombol kembali 3D, judul + subjudul,
/// aksi opsional di kanan. Sama dengan header Pengaturan Umum.
class HudhudSubHeader extends StatelessWidget {
  const HudhudSubHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.titleWidget,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  /// Pengganti judul + subjudul (mis. kolom pencarian).
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: HudhudPlay.outline, width: 2);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      decoration: BoxDecoration(
        color: HudhudPlay.background,
        border: Border(
            bottom: BorderSide(
                color: HudhudPlay.outline.withValues(alpha: 0.6), width: 2)),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: i18n('common.back'),
            child: GestureDetector(
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: HudhudPlay.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border(
                          top: side,
                          left: side,
                          right: side,
                          bottom:
                              BorderSide(color: HudhudPlay.outline, width: 4)),
                    ),
                    child:
                        Icon(Icons.arrow_back, size: 20, color: HudhudPlay.ink),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: titleWidget ?? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(20,
                        weight: FontWeight.w800,
                        color: HudhudPlay.ink,
                        height: 28 / 20)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(11,
                          weight: FontWeight.w600,
                          color: HudhudPlay.inkMuted,
                          height: 14 / 11)),
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

/// [HudhudSubHeader] untuk slot `Scaffold.appBar` (menghormati status bar).
class HudhudSubAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HudhudSubAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: HudhudPlay.background,
        child: SafeArea(
          bottom: false,
          // Tinggi slot appBar tetap, jadi skala teks header dibatasi.
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.0)),
            child: HudhudSubHeader(
                title: title,
                subtitle: subtitle,
                onBack: onBack,
                actions: actions),
          ),
        ),
      );
}
