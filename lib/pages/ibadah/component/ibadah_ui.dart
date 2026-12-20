import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';

/// Komponen bersama layar tab Ibadah (Stitch "Hudhud - Ibadah" dan
/// turunannya): pil label, stat bar ringkas, kartu bertepi bawah 4px,
/// sakelar teal, dan judul halaman.
typedef HC = BerandaColors;

TextStyle hLabel(double size, Color color,
        {FontWeight weight = FontWeight.w700, double? height}) =>
    HudhudPlay.text(size,
        weight: weight,
        color: color,
        height:
            height ?? (size <= 12 ? 16 / 12 : (size <= 14 ? 18 / 14 : 20 / 16)),
        letterSpacing: size <= 12 ? 0.24 : 0);

TextStyle hBody(double size, {Color? color}) => HudhudPlay.text(size,
    color: color ?? HudhudPlay.inkMuted,
    height: size <= 12 ? 16 / 12 : (size <= 14 ? 20 / 14 : 1.5));

TextStyle hHeadline(double size, {Color? color}) => HudhudPlay.text(size,
    weight: size >= 28 ? FontWeight.w800 : FontWeight.w700,
    color: color,
    height: size >= 28 ? 34 / 28 : (size >= 22 ? 28 / 22 : 24 / 18),
    letterSpacing: size >= 28 ? -0.28 : 0);

class HPill extends StatelessWidget {
  const HPill({
    super.key,
    required this.text,
    required this.bg,
    required this.fg,
    this.icon,
    this.iconColor,
    this.border,
    this.size = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    this.bottomEdge,
  });

  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final Color? iconColor;
  final Color? border;
  final double size;
  final EdgeInsets padding;
  final Color? bottomEdge;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: bottomEdge != null
              ? Border(bottom: BorderSide(color: bottomEdge!, width: 2))
              : (border == null ? null : Border.all(color: border!)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: size + 4, color: iconColor ?? fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: hLabel(size, fg)),
            ),
          ],
        ),
      );
}

/// Kartu putih berbingkai 2px dengan tepi bawah 4px yang mengempis saat
/// ditekan (kelas `tactile-btn` di Stitch).
class TactileCard extends StatefulWidget {
  const TactileCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = 12,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final String? semanticLabel;

  @override
  State<TactileCard> createState() => _TactileCardState();
}

class _TactileCardState extends State<TactileCard> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final bottom = _down ? 2.0 : 4.0;
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              }
            : null,
        child: Padding(
          padding: EdgeInsets.only(top: 4 - bottom),
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.color ?? HudhudPlay.surface,
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border(
                top: BorderSide(
                    color: widget.borderColor ?? HudhudPlay.outline, width: 2),
                left: BorderSide(
                    color: widget.borderColor ?? HudhudPlay.outline, width: 2),
                right: BorderSide(
                    color: widget.borderColor ?? HudhudPlay.outline, width: 2),
                bottom: BorderSide(
                    color: widget.borderColor ?? HudhudPlay.outline,
                    width: bottom),
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Stat bar ringkas versi Ibadah: api (emas), permata (teal), hati, lokasi.
class IbadahStatBar extends StatelessWidget {
  const IbadahStatBar({
    super.key,
    required this.streak,
    required this.gems,
    required this.hearts,
    required this.location,
    this.onLocation,
  });

  final int streak;
  final int gems;
  final int hearts;
  final String location;
  final VoidCallback? onLocation;

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    return PlayCard(
      radius: 12,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          HPill(
              text: '$streak',
              icon: Icons.local_fire_department_outlined,
              iconColor: HC.tertiary,
              bg: HC.tertiaryFixed,
              fg: HC.onTertiaryFixed,
              padding: pad),
          const SizedBox(width: 8),
          HPill(
              text: '$gems',
              icon: Icons.diamond_outlined,
              iconColor: HC.secondary,
              bg: HC.secondaryContainer,
              fg: HC.onSecondaryContainer,
              padding: pad),
          const SizedBox(width: 8),
          HPill(
              text: '$hearts',
              icon: Icons.favorite_border,
              iconColor: HC.error,
              bg: HC.errorContainer,
              fg: HC.onErrorContainer,
              padding: pad),
          const Spacer(),
          Flexible(
            flex: 0,
            child: GestureDetector(
              onTap: onLocation,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: HPill(
                  text: location,
                  icon: Icons.location_on_outlined,
                  iconColor: HC.primary,
                  bg: HC.surfaceContainer,
                  fg: HudhudPlay.ink,
                  border: HudhudPlay.outline,
                  padding: pad,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sakelar ala Stitch: trek teal tua, kenop putih.
class HSwitch extends StatelessWidget {
  const HSwitch(
      {super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      toggled: value,
      label: label,
      button: true,
      child: GestureDetector(
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 150),
          width: 52,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? HC.secondary : HC.surfaceHigh,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
                color: value ? HC.secondary : HudhudPlay.outline, width: 2),
          ),
          child: AnimatedAlign(
            duration:
                reduce ? Duration.zero : const Duration(milliseconds: 150),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                  color: HudhudPlay.surface, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bilah atas halaman detail: tombol kembali, judul, aksi opsional.
class IbadahTopBar extends StatelessWidget {
  const IbadahTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
    this.centerTitle = true,
    this.backStyle = BackStyle.plain,
  });

  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final bool centerTitle;
  final BackStyle backStyle;

  @override
  Widget build(BuildContext context) {
    final back = onBack ?? () => Navigator.of(context).maybePop();
    final backButton = backStyle == BackStyle.circle
        ? PlayButton.circle(
            icon: Icon(Icons.arrow_back, color: HudhudPlay.ink, size: 22),
            onPressed: back,
            height: 44,
            semanticLabel: 'Kembali')
        : IconButton(
            tooltip: 'Kembali',
            onPressed: back,
            icon: Icon(Icons.arrow_back, color: HudhudPlay.ink));
    final title = Text(this.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: hHeadline(22)
            .copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3));
    return SizedBox(
      height: 64,
      child: centerTitle
          ? Stack(
              alignment: Alignment.center,
              children: [
                Align(alignment: Alignment.centerLeft, child: backButton),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 104),
                    child: title),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                ),
              ],
            )
          : Row(children: [
              backButton,
              const SizedBox(width: 12),
              Expanded(child: title),
              ...actions,
            ]),
    );
  }
}

enum BackStyle { plain, circle }

void showIbadahToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HudhudPlay.ink,
      content: Text(message, style: hBody(14, color: Colors.white)),
    ));
}
