import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Gaya teks label Stitch: label-sm 12/16 w700, label-md 14/18 w700,
/// label-lg 16/20 w800.
TextStyle ligaLabel(double size, Color color, {FontWeight? weight}) =>
    HudhudPlay.text(size,
        weight: weight ?? (size >= 16 ? FontWeight.w800 : FontWeight.w700),
        color: color,
        height: size == 12 ? 16 / 12 : (size == 14 ? 18 / 14 : 20 / 16),
        letterSpacing: size == 12 ? 0.24 : (size == 16 ? 0.16 : 0));

/// 1240 -> "1.240".
String formatXp(int xp) {
  final s = xp.abs().toString();
  final b = StringBuffer(xp < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// "2026-12-18" -> "18 Des 2026".
String formatTanggal(String ymd) {
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  return '${d.day} ${monthShort(d.month)} ${d.year}';
}

/// Pil kecil berwarna.
class LigaPill extends StatelessWidget {
  const LigaPill({
    super.key,
    required this.text,
    required this.bg,
    required this.fg,
    this.icon,
    this.border,
    this.size = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
  });

  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final Color? border;
  final double size;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: border == null ? null : Border.all(color: border!, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: size + 6, color: fg),
              const SizedBox(width: 6),
            ],
            Text(text, style: ligaLabel(size, fg)),
          ],
        ),
      );
}

/// Tombol kembali bulat berbingkai dengan tepi bawah (Stitch).
class LigaBackButton extends StatelessWidget {
  const LigaBackButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: i18n('liga.kembali'),
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.only(bottom: 3),
            decoration: BoxDecoration(
                color: HudhudPlay.outline, shape: BoxShape.circle),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: HudhudPlay.surface,
                shape: BoxShape.circle,
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Icon(Icons.arrow_back, size: 20, color: HudhudPlay.ink),
            ),
          ),
        ),
      );
}

/// Bilah progres membulat (Stitch: h-3.5, bingkai 1px).
class LigaProgressBar extends StatelessWidget {
  const LigaProgressBar({
    super.key,
    required this.value,
    this.height = 14,
    this.color,
    this.track,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
          color: track ?? BerandaColors.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HudhudPlay.outline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0, 1).toDouble(),
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: color ?? BerandaColors.secondary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Warna lencana menurut [BadgeTone].
({Color bg, Color border, Color fg, Color ring}) badgeColors(BadgeTone tone) =>
    switch (tone) {
      BadgeTone.gold => (
          bg: BerandaColors.tertiaryFixed,
          border: BerandaColors.tertiaryFixedDim,
          fg: BerandaColors.tertiary,
          ring: BerandaColors.tertiaryFixedDim,
        ),
      BadgeTone.teal => (
          bg: BerandaColors.secondaryFixed,
          border: BerandaColors.secondaryFixedDim,
          fg: BerandaColors.secondary,
          ring: BerandaColors.secondary,
        ),
      BadgeTone.terracotta => (
          bg: BerandaColors.primaryFixed,
          border: BerandaColors.primaryFixedDim,
          fg: BerandaColors.primary,
          ring: BerandaColors.primaryContainer,
        ),
    };

/// Kartu lencana ringkas di tab Liga (lingkaran 56).
class LigaBadgeTile extends StatelessWidget {
  const LigaBadgeTile({super.key, required this.badge, this.onTap});

  final BadgeProgress badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = badgeColors(badge.def.tone);
    final locked = !badge.earned && !badge.started;
    final label = badge.def.id == Badges.sholat.id
        ? i18n('liga.badge_hari', args: {'title': badge.def.title, 'n': '${badge.shownTarget}'})
        : badge.def.title;
    Widget circle;
    if (badge.earned) {
      circle =
          _circle(c.bg, c.border, Icon(badge.def.icon, size: 24, color: c.fg));
    } else if (locked) {
      circle = _circle(BerandaColors.surfaceHigh, HudhudPlay.outline,
          Icon(Icons.lock_outline, size: 24, color: HudhudPlay.inkMuted));
    } else {
      circle = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          _circle(BerandaColors.surfaceContainer, HudhudPlay.outline,
              Icon(badge.def.icon, size: 24, color: BerandaColors.secondary)),
          Positioned(
            bottom: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: BerandaColors.secondary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('${badge.value}/${badge.target}',
                  style: HudhudPlay.text(10,
                      weight: FontWeight.w700, color: Colors.white, height: 1)),
            ),
          ),
        ],
      );
    }
    return Semantics(
      button: onTap != null,
      label:
          '$label, ${badge.earned ? i18n('liga.sem_earned') : locked ? i18n('liga.sem_locked') : i18n('liga.sem_progress', args: {'value': '${badge.value}', 'target': '${badge.target}'})}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: locked ? 0.6 : 1,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: HudhudPlay.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Column(
              children: [
                circle,
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    style: ligaLabel(
                            12, locked ? HudhudPlay.inkMuted : HudhudPlay.ink)
                        .copyWith(height: 1.25)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _circle(Color bg, Color border, Widget child) => Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 2),
        ),
        child: child,
      );
}

/// Medali lencana besar di layar Lencana (lingkaran 88 dengan cincin).
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.badge, this.size = 88});

  final BadgeProgress badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = badgeColors(badge.def.tone);
    final ringW = size * 0.07;
    if (badge.earned) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.bg,
                shape: BoxShape.circle,
                border: Border.all(color: c.ring, width: ringW),
              ),
              child: Icon(badge.def.icon,
                  size: size * 0.4,
                  color: badge.def.tone == BadgeTone.gold
                      ? BerandaColors.tertiary
                      : c.fg),
            ),
            Positioned(
              right: -2,
              bottom: 2,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: BerandaColors.secondaryStrong,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child:
                    Icon(Icons.check, size: size * 0.18, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }
    if (!badge.started) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: BerandaColors.surfaceHigh,
          shape: BoxShape.circle,
          border: Border.all(color: HudhudPlay.outline, width: ringW),
        ),
        child: Icon(Icons.lock_outline,
            size: size * 0.36, color: HudhudPlay.inkMuted),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          value: badge.fraction,
          color: c.ring == BerandaColors.tertiaryFixedDim
              ? BerandaColors.tertiary
              : c.ring,
          width: ringW,
        ),
        child: Center(
          child: Icon(badge.def.icon,
              size: size * 0.36,
              color: badge.def.tone == BadgeTone.teal
                  ? BerandaColors.secondary
                  : BerandaColors.primaryContainer),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.width});

  final double value;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inner = rect.deflate(width / 2);
    canvas.drawCircle(
        rect.center, size.width / 2, Paint()..color = Colors.white);
    canvas.drawArc(
        inner,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = BerandaColors.surfaceHigh);
    canvas.drawArc(
        inner,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.width != width;
}

/// Kisi 3 kolom yang tinggi tiap barisnya mengikuti isi (tanpa rasio tetap).
class ThreeColumnGrid extends StatelessWidget {
  const ThreeColumnGrid({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 3) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var j = i; j < i + 3; j++) ...[
              if (j > i) SizedBox(width: gap),
              Expanded(
                  child: j < children.length
                      ? children[j]
                      : const SizedBox.shrink()),
            ],
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}
