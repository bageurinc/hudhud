import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Komponen bersama tab Al-Qur'an, Baca Surah, dan Tilawah Selesai
/// (Stitch "Hudhud - Tab Al-Qur'an" / "Baca Surah" / "Tilawah Selesai").
class QuranColors {
  QuranColors._();

  static Color get surfaceHighest =>
      HudhudPlay.dark ? const Color(0xFF3D312E) : const Color(0xFFECE0DD);

  /// Font resmi LPMQ (Mushaf Standar Indonesia) untuk teks ayat.
  static const arabicFont = 'LPMQ';
}

TextStyle quranLabel(double size, Color color,
        {FontWeight weight = FontWeight.w700, double? letterSpacing}) =>
    HudhudPlay.text(size,
        weight: weight,
        color: color,
        height: size == 12 ? 16 / 12 : (size == 14 ? 18 / 14 : 20 / 16),
        letterSpacing:
            letterSpacing ?? (size == 12 ? 0.24 : (size == 16 ? 0.16 : 0)));

TextStyle arabicStyle(double size,
        {Color? color,
        double? height,
        FontWeight weight = FontWeight.w700}) =>
    TextStyle(
      fontFamily: QuranColors.arabicFont,
      fontSize: size,
      fontWeight: weight,
      color: color ?? HudhudPlay.ink,
      height: height,
    );

/// `mekah`/`madinah` dari API → label Indonesia.
String revelationLabel(String tipe) {
  final t = tipe.toLowerCase();
  if (t.startsWith('mak') || t.startsWith('mek')) return i18n('quran.makkiyah');
  if (t.startsWith('mad')) return i18n('quran.madaniyah');
  return tipe;
}

/// Pil statistik dengan tepi bawah 2px.
class StatPill extends StatelessWidget {
  const StatPill(
      {super.key,
      required this.icon,
      required this.text,
      required this.bg,
      required this.fg,
      required this.edge,
      this.iconColor});

  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;
  final Color edge;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border(bottom: BorderSide(color: edge, width: 2)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: iconColor ?? fg),
          const SizedBox(width: 6),
          Text(text, style: quranLabel(14, fg)),
        ]),
      );
}

/// Bar statistik: streak, permata (XP), nyawa, dan Juz aktif.
class QuranStatBar extends StatelessWidget {
  const QuranStatBar({
    super.key,
    required this.streak,
    required this.gems,
    required this.hearts,
    this.juzLabel,
  });

  final int streak;
  final int gems;
  final int hearts;
  final String? juzLabel;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                StatPill(
                  icon: Icons.local_fire_department,
                  text: '$streak',
                  bg: BerandaColors.primaryFixed,
                  fg: BerandaColors.onPrimaryFixedVariant,
                  iconColor: BerandaColors.primary,
                  edge: BerandaColors.primaryFixedDim,
                ),
                StatPill(
                  icon: Icons.diamond,
                  text: '$gems',
                  bg: BerandaColors.secondaryFixed,
                  fg: BerandaColors.onSecondaryFixedVariant,
                  iconColor: BerandaColors.secondary,
                  edge: BerandaColors.secondaryFixedDim,
                ),
                StatPill(
                  icon: Icons.favorite,
                  text: '$hearts',
                  bg: BerandaColors.errorContainer.withValues(alpha: .6),
                  fg: BerandaColors.onErrorContainer,
                  iconColor: BerandaColors.error,
                  edge: BerandaColors.error.withValues(alpha: .25),
                ),
              ]),
            ),
            if (juzLabel != null) ...[
              const SizedBox(width: 8),
              Text(juzLabel!,
                  style: quranLabel(11, HudhudPlay.inkMuted,
                      weight: FontWeight.w700)),
            ],
          ],
        ),
      );
}

/// Bintang 8 sudut (dua persegi bertumpuk) berisi angka.
class StarBadge extends StatelessWidget {
  const StarBadge({
    super.key,
    required this.label,
    required this.fill,
    required this.border,
    required this.fg,
    this.size = 44,
  });

  final String label;
  final Color fill;
  final Color border;
  final Color fg;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarPainter(fill, border),
          child: Center(
            child: Text(label,
                style: quranLabel(label.length > 2 ? 12 : 14, fg)
                    .copyWith(height: 1)),
          ),
        ),
      );
}

/// Gabungan dua persegi (satu diputar 45°) sebagai bintang 8 sudut.
Path eightPointStar(Offset c, double half) {
  final path = Path();
  final outer = half * math.sqrt2;
  final inner = half / math.cos(math.pi / 8);
  for (var k = 0; k < 8; k++) {
    final a = k * math.pi / 4 - math.pi / 2;
    final b = a + math.pi / 8;
    final p1 = c + Offset(math.cos(a), math.sin(a)) * outer;
    final p2 = c + Offset(math.cos(b), math.sin(b)) * inner;
    if (k == 0) {
      path.moveTo(p1.dx, p1.dy);
    } else {
      path.lineTo(p1.dx, p1.dy);
    }
    path.lineTo(p2.dx, p2.dy);
  }
  return path..close();
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.fill, this.border);
  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    // Persegi 36px dalam kotak 44px (inset 4), bingkai 2px.
    final half = (size.width - 8) / 2 - 1;
    final path = eightPointStar(size.center(Offset.zero), half);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = border);
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.fill != fill || old.border != border;
}

/// Cincin progres emas (viewBox 36, r 14, stroke 4).
class GoldRing extends StatelessWidget {
  const GoldRing({super.key, required this.value, this.size = 32});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GoldRingPainter(value)),
      );
}

class _GoldRingPainter extends CustomPainter {
  _GoldRingPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 36;
    final rect =
        Rect.fromCircle(center: size.center(Offset.zero), radius: 14 * scale);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * scale
      ..color = QuranColors.surfaceHighest;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (value <= 0) return;
    paint
      ..color = BerandaColors.tertiaryFixedDim
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
        rect, -math.pi / 2, math.pi * 2 * value.clamp(0, 1), false, paint);
  }

  @override
  bool shouldRepaint(_GoldRingPainter old) => old.value != value;
}

/// Bar progres tebal dengan bingkai tipis.
class PlayProgressBar extends StatelessWidget {
  const PlayProgressBar(
      {super.key,
      required this.value,
      this.height = 16,
      this.track,
      this.borderColor});

  final double value;
  final double height;
  final Color? track;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: track ?? BerandaColors.surfaceHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor ?? HudhudPlay.outline),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0, 1).toDouble(),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: BerandaColors.primaryContainer,
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
            ),
          ),
        ),
      );
}

/// Pil tab 3D (Surah / Juz / Mushaf / Bookmark).
class TabPill extends StatelessWidget {
  const TabPill(
      {super.key,
      required this.label,
      required this.active,
      required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: active ? BerandaColors.primary : HudhudPlay.outline,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                  horizontal: active ? 20 : 18, vertical: 8),
              decoration: BoxDecoration(
                color: active ? BerandaColors.primaryContainer : HudhudPlay.surface,
                borderRadius: BorderRadius.circular(999),
                border: active
                    ? null
                    : Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Text(label,
                  style:
                      quranLabel(14, active ? Colors.white : HudhudPlay.ink)),
            ),
          ),
        ),
      );
}

/// Tombol ikon bulat putih berbingkai 2px.
class OutlinedCircleButton extends StatelessWidget {
  const OutlinedCircleButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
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
              child: Icon(icon, size: 20, color: HudhudPlay.ink),
            ),
          ),
        ),
      );
}
