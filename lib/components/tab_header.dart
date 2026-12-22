import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';

/// Header tab utama (Al-Qur'an, Ibadah, Akun): ubin ikon 3D, judul + subjudul
/// dan tombol aksi kotak 40 dp, sama dengan header Beranda.
class HudhudTabHeader extends StatelessWidget {
  const HudhudTabHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.tileColor,
    this.tileEdge,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final Color? tileColor;
  final Color? tileEdge;
  final Color? iconColor;

  /// Tombol aksi kotak 40 dp bergaya 3D.
  static Widget boxButton({
    required IconData icon,
    required Color iconColor,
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
                color: HudhudPlay.outline,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: HudhudPlay.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final edge = tileEdge ?? BerandaColors.primaryFixedDim;
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(
              color: edge,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: edge, width: 2),
            ),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tileColor ?? BerandaColors.primaryFixed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  size: 21,
                  color: iconColor ?? BerandaColors.onPrimaryFixedVariant),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(20,
                        weight: FontWeight.w800,
                        height: 22 / 20,
                        letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(11,
                        weight: FontWeight.w700,
                        color: BerandaColors.primary,
                        height: 14 / 11)),
              ],
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            actions[i],
          ],
        ]),
      ),
    );
  }
}
