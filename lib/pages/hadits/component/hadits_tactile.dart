import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';

/// Tombol kotak 3D Stitch: bingkai 2px, sisi bawah 4px.
class HaditsTactile extends StatelessWidget {
  const HaditsTactile({
    required this.size,
    required this.radius,
    required this.child,
    required this.onTap,
    this.active = false,
    this.tooltip,
  });

  final double size;
  final double radius;
  final Widget child;
  final VoidCallback? onTap;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final edge = active ? HudhudPlay.primary : HudhudPlay.outline;
    final side = BorderSide(color: edge, width: 2);
    final box = Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? HudhudPlay.primaryFixed.withValues(alpha: 0.5)
              : (size == 36
                  ? (HudhudPlay.dark ? const Color(0xFF2E2320) : const Color(0xFFF7F3EE))
                  : HudhudPlay.surface),
          borderRadius: BorderRadius.circular(radius),
          border: Border(
              top: side,
              left: side,
              right: side,
              bottom: BorderSide(color: edge, width: 4)),
        ),
        child: child,
      ),
    );
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: box,
      ),
    );
  }
}
