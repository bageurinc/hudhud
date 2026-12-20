import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Token warna & tipografi dari design system Stitch "Hudhud" (gamified):
/// kartu putih berbingkai 2px, tombol pil 3D dengan tepi bawah 4px,
/// dan Nunito Sans di semua level.
class HudhudPlay {
  HudhudPlay._();

  static const String font = 'NunitoSans';

  /// `true` saat tema gelap aktif. Diatur oleh [HudhudThemeScope] di atas
  /// semua halaman; setiap token warna di bawah membaca nilai ini.
  static bool dark = false;

  /// Putih di tema terang; latar kartu di tema gelap. Pakai untuk latar
  /// kartu/panel yang dulu memakai `Colors.white`.
  static Color get surface => dark ? const Color(0xFF271D1A) : Colors.white;

  static Color get background =>
      dark ? const Color(0xFF1A1210) : const Color(0xFFFFF8F6);
  static Color get card => dark ? Color(0xFF271D1A) : Colors.white;
  static Color get outline =>
      dark ? const Color(0xFF53433F) : const Color(0xFFDDC0B9);
  static Color get ink =>
      dark ? const Color(0xFFF1DFDA) : const Color(0xFF201A18);
  static Color get inkMuted =>
      dark ? const Color(0xFFD8C2BC) : const Color(0xFF56423D);
  static Color get hint =>
      dark ? const Color(0xFFA08C87) : const Color(0xFF8A726B);

  static Color get primary =>
      dark ? const Color(0xFFBD5537) : const Color(0xFFBD5537);
  static Color get primaryEdge =>
      dark ? const Color(0xFF7A2A12) : const Color(0xFF9D3E21);
  static Color get primarySoft =>
      dark ? const Color(0xFF2E1D18) : const Color(0xFFFFF1ED);
  static Color get primaryFixed =>
      dark ? const Color(0xFF5C2414) : const Color(0xFFFFDBD1);
  static Color get focus =>
      dark ? const Color(0xFFFF8A65) : const Color(0xFFE0704F);

  static Color get teal =>
      dark ? const Color(0xFF74D8C5) : const Color(0xFF006B5E);
  static Color get tealSoft =>
      dark ? const Color(0xFF005046) : const Color(0xFF8DF1DE);
  static Color get gold =>
      dark ? const Color(0xFFF9BD3D) : const Color(0xFF785600);
  static Color get goldSoft =>
      dark ? const Color(0xFF5B4000) : const Color(0xFFFFDEA6);
  static Color get goldInk =>
      dark ? const Color(0xFFFFDEA6) : const Color(0xFF271900);
  static Color get danger =>
      dark ? const Color(0xFFFFB4AB) : const Color(0xFFBA1A1A);
  static Color get dangerSoft =>
      dark ? const Color(0xFF93000A) : const Color(0xFFFFDAD6);

  static const double radiusCard = 16;
  static const double radiusInput = 16;
  static const double radiusOption = 12;

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color? color,
    double? height,
    double letterSpacing = 0,
    TextDecoration? decoration,
  }) =>
      TextStyle(
        fontFamily: font,
        fontSize: size,
        fontWeight: weight,
        color: color ?? ink,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
        decorationColor: color ?? ink,
      );
}

/// Kartu putih dengan bingkai 2px.
class PlayCard extends StatelessWidget {
  const PlayCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = HudhudPlay.radiusCard,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? HudhudPlay.card,
          border:
              Border.all(color: borderColor ?? HudhudPlay.outline, width: 2),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      );
}

enum PlayButtonVariant { primary, secondary }

/// Tombol pil "3D": tepi bawah 4px yang mengempis saat ditekan.
class PlayButton extends StatefulWidget {
  const PlayButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PlayButtonVariant.primary,
    this.leading,
    this.height = 42,
    this.loading = false,
    this.uppercase = true,
    this.outlinedPrimary = false,
    this.circle = false,
    this.semanticLabel,
    this.labelSize = 16,
    this.labelWeight = FontWeight.w800,
    this.fillColor,
    this.edgeColor,
    this.foregroundColor,
    this.padding = 20,
    this.gap = 12,
    this.trailing,
    this.borderColor,
    this.maxLines = 1,
  });

  /// Tombol bulat (mis. tombol kembali) berisi [leading].
  const PlayButton.circle({
    super.key,
    required Widget icon,
    required this.onPressed,
    this.height = 44,
    required String this.semanticLabel,
  })  : label = '',
        leading = icon,
        variant = PlayButtonVariant.secondary,
        loading = false,
        uppercase = false,
        outlinedPrimary = false,
        labelSize = 16,
        labelWeight = FontWeight.w800,
        fillColor = null,
        edgeColor = null,
        foregroundColor = null,
        padding = 0,
        gap = 0,
        trailing = null,
        borderColor = null,
        maxLines = 1,
        circle = true;

  final String label;
  final VoidCallback? onPressed;
  final PlayButtonVariant variant;
  final Widget? leading;

  /// Tinggi total termasuk tepi bawah.
  final double height;
  final bool loading;
  final bool uppercase;

  /// Primary dengan bingkai 2px warna tepi (dipakai di kartu masuk).
  final bool outlinedPrimary;
  final bool circle;
  final String? semanticLabel;
  final double labelSize;
  final FontWeight labelWeight;

  /// Warna kustom (mis. tombol sholat terakota tua / hijau toska).
  final Color? fillColor;
  final Color? edgeColor;
  final Color? foregroundColor;

  /// Padding horizontal isi tombol.
  final double padding;

  /// Jarak ikon dan label.
  final double gap;

  /// Widget setelah label (mis. pil "+10 XP").
  final Widget? trailing;

  /// Bingkai 2px kustom (mis. tombol Keluar merah).
  final Color? borderColor;

  /// Baris label maksimum (default 1, terpotong elipsis).
  final int maxLines;

  @override
  State<PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<PlayButton> {
  static const double _edge = 4;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.variant == PlayButtonVariant.primary;
    final fill =
        widget.fillColor ?? (primary ? HudhudPlay.primary : HudhudPlay.card);
    final edgeColor = widget.edgeColor ??
        (primary ? HudhudPlay.primaryEdge : HudhudPlay.outline);
    final border = widget.borderColor != null
        ? Border.all(color: widget.borderColor!, width: 2)
        : primary
            ? (widget.outlinedPrimary
                ? Border.all(color: HudhudPlay.primaryEdge, width: 2)
                : null)
            : Border.all(color: HudhudPlay.outline, width: 2);
    final fg =
        widget.foregroundColor ?? (primary ? Colors.white : HudhudPlay.ink);
    final edge = _pressed ? 0.0 : _edge;
    final shape = widget.circle ? BoxShape.circle : BoxShape.rectangle;
    final radius = widget.circle ? null : BorderRadius.circular(widget.height);

    final content = widget.loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.leading != null) widget.leading!,
              if (widget.leading != null && widget.label.isNotEmpty)
                SizedBox(width: widget.gap),
              if (widget.label.isNotEmpty)
                Flexible(
                  child: Text(
                    widget.uppercase
                        ? widget.label.toUpperCase()
                        : widget.label,
                    maxLines: widget.maxLines,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: HudhudPlay.text(widget.labelSize,
                        weight: widget.labelWeight,
                        color: fg,
                        height: 1.25,
                        letterSpacing: widget.uppercase ? 0.4 : 0),
                  ),
                ),
              if (widget.trailing != null) ...[
                SizedBox(width: widget.gap),
                widget.trailing!,
              ],
            ],
          );

    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 70);

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: Opacity(
          opacity: widget.onPressed == null ? 0.55 : 1,
          child: SizedBox(
            height: widget.height,
            width: widget.circle ? widget.height : null,
            child: AnimatedPadding(
              duration: duration,
              padding: EdgeInsets.only(top: _edge - edge),
              child: AnimatedContainer(
                duration: duration,
                padding: EdgeInsets.only(bottom: edge),
                decoration: BoxDecoration(
                    color: edgeColor, shape: shape, borderRadius: radius),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(
                      horizontal: widget.circle ? 0 : widget.padding),
                  decoration: BoxDecoration(
                    color: fill,
                    shape: shape,
                    borderRadius: radius,
                    border: border,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kotak ikon berwarna 40x40 (mis. daftar fitur onboarding).
class PlayIconTile extends StatelessWidget {
  const PlayIconTile(
      {super.key,
      required this.icon,
      required this.background,
      required this.color,
      this.size = 40});

  final IconData icon;
  final Color background;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: color, size: 22),
      );
}
