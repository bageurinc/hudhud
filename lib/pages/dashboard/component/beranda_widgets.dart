import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Warna tambahan dari design system Stitch "Hudhud" (Beranda).
class BerandaColors {
  BerandaColors._();

  /// Warna isi tombol/lingkaran berteks putih: tetap gelap di kedua tema
  /// (di tema gelap, [primary]/[secondary]/[tertiary] jadi terang untuk teks).
  static const primaryStrong = Color(0xFF9D3E21);
  static const secondaryStrong = Color(0xFF006B5E);
  static const tertiaryStrong = Color(0xFF785600);
  static const primaryEdgeStrong = Color(0xFF3B0A00);
  static const secondaryEdgeStrong = Color(0xFF005046);

  static Color get primary =>
      HudhudPlay.dark ? const Color(0xFFFFB5A0) : const Color(0xFF9D3E21);
  static Color get primaryContainer =>
      HudhudPlay.dark ? const Color(0xFFBD5537) : const Color(0xFFBD5537);
  static Color get primaryFixed =>
      HudhudPlay.dark ? const Color(0xFF5C2414) : const Color(0xFFFFDBD1);
  static Color get primaryFixedDim =>
      HudhudPlay.dark ? const Color(0xFF9D3E21) : const Color(0xFFFFB5A0);
  static Color get onPrimaryFixed =>
      HudhudPlay.dark ? const Color(0xFFFFDBD1) : const Color(0xFF3B0A00);
  static Color get onPrimaryFixedVariant =>
      HudhudPlay.dark ? const Color(0xFFFFB5A0) : const Color(0xFF80290E);
  static Color get secondary =>
      HudhudPlay.dark ? const Color(0xFF74D8C5) : const Color(0xFF006B5E);
  static Color get onSecondaryFixedVariant =>
      HudhudPlay.dark ? const Color(0xFF90F4E1) : const Color(0xFF005046);
  static Color get secondaryContainer =>
      HudhudPlay.dark ? const Color(0xFF005046) : const Color(0xFF8DF1DE);
  static Color get onSecondaryContainer =>
      HudhudPlay.dark ? const Color(0xFF8DF1DE) : const Color(0xFF006F62);
  static Color get secondaryFixed =>
      HudhudPlay.dark ? const Color(0xFF005046) : const Color(0xFF90F4E1);
  static Color get secondaryFixedDim =>
      HudhudPlay.dark ? const Color(0xFF00897A) : const Color(0xFF74D8C5);
  static Color get tertiary =>
      HudhudPlay.dark ? const Color(0xFFF9BD3D) : const Color(0xFF785600);
  static Color get tertiaryFixed =>
      HudhudPlay.dark ? const Color(0xFF5B4000) : const Color(0xFFFFDEA6);
  static Color get tertiaryFixedDim =>
      HudhudPlay.dark ? const Color(0xFFC99A2E) : const Color(0xFFF9BD3D);
  static Color get onTertiaryFixed =>
      HudhudPlay.dark ? const Color(0xFFFFDEA6) : const Color(0xFF271900);
  static Color get errorContainer =>
      HudhudPlay.dark ? const Color(0xFF93000A) : const Color(0xFFFFDAD6);
  static Color get onErrorContainer =>
      HudhudPlay.dark ? const Color(0xFFFFDAD6) : const Color(0xFF93000A);
  static Color get error =>
      HudhudPlay.dark ? const Color(0xFFFFB4AB) : const Color(0xFFBA1A1A);
  static Color get surfaceLow =>
      HudhudPlay.dark ? const Color(0xFF231917) : const Color(0xFFFDF1ED);
  static Color get surfaceContainer =>
      HudhudPlay.dark ? const Color(0xFF2A201D) : const Color(0xFFF7EBE8);
  static Color get surfaceHigh =>
      HudhudPlay.dark ? const Color(0xFF352A27) : const Color(0xFFF2E6E2);
}

TextStyle _label(double size, Color color, {FontWeight w = FontWeight.w700}) =>
    HudhudPlay.text(size,
        weight: w,
        color: color,
        height: size == 12 ? 16 / 12 : (size == 14 ? 18 / 14 : 20 / 16),
        letterSpacing: size == 12 ? 0.24 : (size == 16 ? 0.16 : 0));

/// Lingkaran/kotak "3D" dengan tepi bawah 4px.
class Raised extends StatelessWidget {
  const Raised({
    super.key,
    required this.size,
    required this.fill,
    required this.edge,
    required this.child,
    this.radius,
  });

  final double size;
  final Color fill;
  final Color edge;
  final Widget child;

  /// `null` = lingkaran.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final shape = radius == null ? BoxShape.circle : BoxShape.rectangle;
    final r = radius == null ? null : BorderRadius.circular(radius!);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(color: edge, shape: shape, borderRadius: r),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, shape: shape, borderRadius: r),
        child: child,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.bg,
    required this.fg,
    this.icon,
    this.iconColor,
    this.radius = 999,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
  });

  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final Color? iconColor;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: iconColor ?? fg),
              const SizedBox(width: 6),
            ],
            Flexible(child: Text(text, style: _label(12, fg))),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// 1. Header

const _hudhudHeaderSvg = '''
<svg viewBox="0 0 40 40" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M13 13L15.5 6.5L20 11L24.5 6.5L27 13Z" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.8"/>
<circle cx="20" cy="23" r="11" fill="#bd5537" stroke="#80290e" stroke-width="1.8"/>
<ellipse cx="20" cy="25.5" rx="6.5" ry="5.5" fill="#ffdbd1"/>
<circle cx="16" cy="20.5" r="2.6" fill="#ffffff"/>
<circle cx="24" cy="20.5" r="2.6" fill="#ffffff"/>
<circle cx="16.3" cy="20.5" r="1.4" fill="#1c1c19"/>
<circle cx="24.3" cy="20.5" r="1.4" fill="#1c1c19"/>
<path d="M18 22.5L22 22.5L20 26Z" fill="#f9bd3d" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.4"/>
</svg>
''';

class BerandaHeader extends StatelessWidget {
  const BerandaHeader({
    super.key,
    required this.onNotification,
    this.unreadCount = 0,
    this.showProBadge = false,
  });

  final VoidCallback onNotification;
  final int unreadCount;
  final bool showProBadge;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: BerandaColors.primaryFixedDim,
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: BerandaColors.primaryFixedDim, width: 2),
              ),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BerandaColors.primaryFixed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SvgPicture.string(_hudhudHeaderSvg,
                    width: 28, height: 28),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Hudhud',
                        style: HudhudPlay.text(20,
                            weight: FontWeight.w800,
                            color: HudhudPlay.ink,
                            height: 22 / 20,
                            letterSpacing: -0.5)),
                    if (showProBadge) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: BerandaColors.tertiaryFixed,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: BerandaColors.tertiaryFixedDim, width: 1),
                        ),
                        child: Text('PRO',
                            style: HudhudPlay.text(10,
                                weight: FontWeight.w800,
                                color: BerandaColors.onTertiaryFixed,
                                height: 1)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(context.t('beranda.tagline'),
                    style: HudhudPlay.text(11,
                        weight: FontWeight.w700,
                        color: BerandaColors.primary,
                        height: 14 / 11)),
              ],
            ),
            const Spacer(),
            Semantics(
              button: true,
              label: context.t('beranda.notifications'),
              child: GestureDetector(
                onTap: onNotification,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: HudhudPlay.outline,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: HudhudPlay.outline, width: 2),
                      ),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: HudhudPlay.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.notifications_active,
                            size: 21, color: BerandaColors.tertiary),
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        top: -6,
                        right: -6,
                        child: Container(
                          constraints: const BoxConstraints(
                              minWidth: 20, minHeight: 20),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BerandaColors.primaryStrong,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color: HudhudPlay.background, width: 2),
                          ),
                          child: Text('$unreadCount',
                              style: HudhudPlay.text(10,
                                  weight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// 2. Stat bar

class StatBar extends StatelessWidget {
  const StatBar({
    super.key,
    required this.streak,
    required this.gems,
    required this.hearts,
    required this.location,
    required this.onLocation,
  });

  final int streak;
  final int gems;
  final int hearts;
  final String location;
  final VoidCallback? onLocation;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            _Pill(
              text: '$streak',
              icon: Icons.local_fire_department,
              iconColor: BerandaColors.primary,
              bg: BerandaColors.primaryFixed,
              fg: BerandaColors.onPrimaryFixedVariant,
              radius: 8,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            const SizedBox(width: 8),
            _Pill(
              text: '$gems',
              icon: Icons.diamond,
              iconColor: BerandaColors.secondary,
              bg: BerandaColors.secondaryFixed,
              fg: BerandaColors.onSecondaryFixedVariant,
              radius: 8,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            const SizedBox(width: 8),
            _Pill(
              text: '$hearts',
              icon: Icons.favorite,
              iconColor: BerandaColors.error,
              bg: BerandaColors.errorContainer,
              fg: BerandaColors.onErrorContainer,
              radius: 8,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: onLocation,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: BerandaColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: HudhudPlay.outline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 16, color: BerandaColors.primary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _label(12, HudhudPlay.inkMuted)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// 3. Sapaan maskot

class MascotGreeting extends StatelessWidget {
  const MascotGreeting(
      {super.key, required this.name, required this.remaining});

  final String name;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final body = HudhudPlay.text(14, height: 20 / 14);
    final strong = body.copyWith(
        color: BerandaColors.primary, fontWeight: FontWeight.w800);
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: BerandaColors.tertiaryFixed,
            shape: BoxShape.circle,
            border: Border.all(color: HudhudPlay.outline, width: 2),
            image: const DecorationImage(
              image: AssetImage('assets/img/hudhud/mascot_avatar.png'),
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: PlayCard(
            child: Text.rich(
              remaining > 0
                  ? TextSpan(children: [
                      TextSpan(
                          text: context
                              .t('beranda.greeting', args: {'name': name})),
                      TextSpan(
                          text: context.t('beranda.remaining',
                              args: {'count': '$remaining'}),
                          style: strong),
                      TextSpan(text: context.t('beranda.remaining_suffix')),
                    ])
                  : TextSpan(children: [
                      TextSpan(
                          text: context
                              .t('beranda.greeting', args: {'name': name})),
                      TextSpan(
                          text: context.t('beranda.target_done'),
                          style: strong),
                      TextSpan(text: context.t('beranda.alhamdulillah')),
                    ]),
              style: body,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Kartu sholat berikutnya

enum PrayerBubbleState { done, current, pending }

class NextPrayerCard extends StatelessWidget {
  const NextPrayerCard({
    super.key,
    required this.items,
    required this.next,
    required this.remaining,
    required this.states,
    required this.markTarget,
    required this.onMark,
    this.onUndo,
    this.onInfo,
  });

  final List<ShalatTimeItem> items;
  final ShalatTimeItem next;
  final Duration remaining;
  final Map<int, PrayerBubbleState> states;

  /// Sholat yang akan ditandai tombol; `null` bila semua sudah/ belum waktunya.
  final ShalatTimeItem? markTarget;
  final VoidCallback onMark;

  /// Ketuk bubble sholat yang sudah ditandai untuk membatalkannya.
  final void Function(ShalatTimeItem item)? onUndo;

  /// Ketukan tombol saat tidak ada sholat yang bisa ditandai.
  final VoidCallback? onInfo;

  static String formatRemaining(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h > 0) {
      return t('beranda.prayer.hours_left', args: {'h': '$h', 'm': '$m'});
    }
    if (m > 0) return t('beranda.prayer.minutes_left', args: {'m': '$m'});
    return t('beranda.prayer.soon');
  }

  static IconData _icon(int id) => switch (id) {
        1 => Icons.wb_twilight,
        2 => Icons.light_mode_outlined,
        3 => Icons.wb_sunny_outlined,
        4 => Icons.nights_stay_outlined,
        _ => Icons.bedtime_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final allDone = markTarget == null &&
        states.values.any((s) => s == PrayerBubbleState.done);
    return PlayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: BerandaColors.primaryFixed,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: BerandaColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          context.t('beranda.prayer.next'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _label(
                              12, BerandaColors.onPrimaryFixedVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: BerandaColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: HudhudPlay.outline, width: 1.5),
                  ),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: '${context.t('beranda.prayer.to_adzan', args: {
                              'time': ''
                            }).trim()} ',
                        style: _label(12, HudhudPlay.inkMuted,
                            w: FontWeight.w600),
                      ),
                      TextSpan(
                        text: formatRemaining(remaining),
                        style: _label(12, BerandaColors.primary,
                            w: FontWeight.w800),
                      ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${prayerName(next.label)} '),
              TextSpan(
                  text: next.waktu,
                  style: TextStyle(color: BerandaColors.primary)),
            ]),
            style: HudhudPlay.text(32,
                weight: FontWeight.w800, height: 38 / 32, letterSpacing: -0.64),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final item in items)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onUndo != null &&
                            states[item.id] == PrayerBubbleState.done
                        ? () => onUndo!(item)
                        : null,
                    child: _PrayerBubble(
                      label: prayerName(item.label),
                      icon: _icon(item.id),
                      state: states[item.id] ?? PrayerBubbleState.pending,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: PlayButton(
              label: markTarget != null
                  ? context.t('beranda.prayer.mark')
                  : context.t(allDone
                      ? 'beranda.prayer.all_done'
                      : 'beranda.prayer.not_yet'),
              semanticLabel: markTarget != null
                  ? context.t('beranda.prayer.mark_semantics',
                      args: {'prayer': prayerName(markTarget!.label)})
                  : null,
              uppercase: false,
              height: 48,
              gap: 8,
              leading: const Icon(Icons.check_circle_outline,
                  size: 20, color: Colors.white),
              fillColor: markTarget != null || !allDone
                  ? BerandaColors.primaryStrong
                  : BerandaColors.secondaryStrong,
              edgeColor: markTarget != null || !allDone
                  ? const Color(0xFF3B0A00)
                  : const Color(0xFF005046),
              onPressed: markTarget != null ? onMark : (onInfo ?? () {}),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerBubble extends StatelessWidget {
  const _PrayerBubble(
      {required this.label, required this.icon, required this.state});

  final String label;
  final IconData icon;
  final PrayerBubbleState state;

  @override
  Widget build(BuildContext context) {
    final (bg, edge, fg, labelColor, border) = switch (state) {
      PrayerBubbleState.done => (
          BerandaColors.secondaryStrong,
          BerandaColors.secondaryEdgeStrong,
          Colors.white,
          BerandaColors.secondary,
          null
        ),
      PrayerBubbleState.current => (
          BerandaColors.primaryFixed,
          null,
          BerandaColors.primary,
          BerandaColors.primary,
          BerandaColors.primary
        ),
      PrayerBubbleState.pending => (
          BerandaColors.surfaceContainer,
          null,
          HudhudPlay.inkMuted,
          HudhudPlay.inkMuted,
          HudhudPlay.outline
        ),
    };
    return Semantics(
      label: '$label, ${context.t(switch (state) {
        PrayerBubbleState.done => 'beranda.prayer.state_done',
        PrayerBubbleState.current => 'beranda.prayer.state_current',
        PrayerBubbleState.pending => 'beranda.prayer.state_pending',
      })}',
      excludeSemantics: true,
      child: Column(
        children: [
          edge != null
              ? Raised(
                  size: 44,
                  fill: bg,
                  edge: edge,
                  child: Icon(Icons.check, size: 20, color: fg),
                )
              : Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    shape: BoxShape.circle,
                    border: border == null
                        ? null
                        : Border.all(color: border, width: 2),
                  ),
                  child: Icon(
                    icon,
                    size: state == PrayerBubbleState.pending ? 18 : 20,
                    color: fg,
                  ),
                ),
          const SizedBox(height: 6),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.visible,
              softWrap: false,
              style: _label(12, labelColor,
                  w: state == PrayerBubbleState.current
                      ? FontWeight.w800
                      : FontWeight.w700)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Target harian

class DailyTargetCard extends StatelessWidget {
  const DailyTargetCard(
      {super.key, required this.progress, required this.onToggle});

  final DailyProgress progress;
  final ValueChanged<DailyMission> onToggle;

  @override
  Widget build(BuildContext context) {
    final missions = DailyMission.all;
    final done = missions.where((m) => progress.isMissionDone(m.id)).length;
    return PlayCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('beranda.daily_target'),
                        style: HudhudPlay.text(18,
                            weight: FontWeight.w800, height: 24 / 18)),
                    const SizedBox(height: 2),
                    Text(context.t('beranda.daily_target_sub'),
                        style: HudhudPlay.text(13,
                            weight: FontWeight.w500,
                            color: HudhudPlay.inkMuted)),
                  ],
                ),
              ),
              _ProgressRing(
                  value: done / missions.length,
                  label: '$done/${missions.length}'),
            ],
          ),
          const SizedBox(height: 16),
          for (final (i, m) in missions.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            _MissionRow(
              mission: m,
              done: progress.isMissionDone(m.id),
              onTap: () => onToggle(m),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.label});
  final double value;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 56,
        height: 56,
        child: CustomPaint(
          painter: _RingPainter(value),
          child: Center(
              child: Text(label,
                  style: _label(12, HudhudPlay.ink, w: FontWeight.w800))),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 36, jari-jari 15.9155, stroke 4.
    final scale = size.width / 36;
    final stroke = 4 * scale;
    final rect = Rect.fromCircle(
        center: size.center(Offset.zero), radius: 15.9155 * scale);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = BerandaColors.surfaceHigh;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = BerandaColors.secondary;
    canvas.drawArc(
        rect, -math.pi / 2, math.pi * 2 * value.clamp(0, 1), false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _MissionRow extends StatelessWidget {
  const _MissionRow(
      {required this.mission, required this.done, required this.onTap});

  final DailyMission mission;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: done,
        label: i18n('lainnya.xp_2', args: {
          'localizedLabel': mission.localizedLabel,
          'xp': '${mission.xp}'
        }),
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: done
                  ? Color.alphaBlend(
                      BerandaColors.secondaryFixed.withValues(alpha: .4),
                      HudhudPlay.surface)
                  : BerandaColors.surfaceLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: done
                      ? BerandaColors.secondaryFixedDim
                      : HudhudPlay.outline),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: done ? BerandaColors.secondaryStrong : HudhudPlay.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: done
                        ? null
                        : Border.all(color: HudhudPlay.outline, width: 2),
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    mission.localizedLabel,
                    style: HudhudPlay.text(14,
                        height: 20 / 14,
                        color: done ? HudhudPlay.inkMuted : HudhudPlay.ink,
                        decoration: done ? TextDecoration.lineThrough : null),
                  ),
                ),
                const SizedBox(width: 8),
                _Pill(
                  text: i18n('lainnya.xp_3', args: {'xp': '${mission.xp}'}),
                  bg: done
                      ? BerandaColors.tertiaryFixed
                      : (HudhudPlay.dark
                          ? BerandaColors.tertiaryFixed
                          : const Color(0xFFFFC244)),
                  fg: done
                      ? BerandaColors.onTertiaryFixed
                      : (HudhudPlay.dark
                          ? BerandaColors.onTertiaryFixed
                          : const Color(0xFF715000)),
                  radius: 8,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                ),
              ],
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// 6. Perjalanan Qur'an

class QuranJourney {
  const QuranJourney({
    required this.done,
    required this.currentLabel,
    required this.locked,
  });

  final List<String> done;
  final String currentLabel;
  final List<String> locked;

  static const int _segment = 10;

  static String _range(String surah, int from, int to) =>
      from == to ? '$surah $from' : '$surah $from-$to';

  /// Bangun jalur dari bacaan terakhir. Segmen 10 ayat: 2 segmen
  /// sebelumnya selesai, segmen berjalan, lalu 2 segmen terkunci.
  factory QuranJourney.fromLastRead(
      {String? surah, int? ayat, int? totalAyat}) {
    if (surah == null || surah.isEmpty || ayat == null || ayat <= 0) {
      return QuranJourney(
        done: const [],
        currentLabel: t('beranda.journey.start_first'),
        locked: ['Al-Baqarah 1-10', i18n('lainnya.al_baqarah_11_20')],
      );
    }
    final total = (totalAyat ?? 0) > 0 ? totalAyat! : 1 << 20;
    final next = ayat + 1;
    if (next > total) {
      return QuranJourney(
        done: [
          if (total > _segment)
            _range(surah, ((total - 1) ~/ _segment - 1) * _segment + 1,
                ((total - 1) ~/ _segment) * _segment),
          _range(surah, ((total - 1) ~/ _segment) * _segment + 1, total),
        ],
        currentLabel: t('beranda.journey.next_surah'),
        locked: const [],
      );
    }
    final seg = (next - 1) ~/ _segment;
    return QuranJourney(
      done: [
        for (var s = math.max(0, seg - 2); s < seg; s++)
          _range(surah, s * _segment + 1, (s + 1) * _segment),
      ],
      currentLabel: t('beranda.journey.continue',
          args: {'surah': surah, 'ayat': '$next'}),
      locked: [
        for (var s = seg + 1; s <= seg + 2; s++)
          if (s * _segment + 1 <= total)
            _range(
                surah, s * _segment + 1, math.min((s + 1) * _segment, total)),
      ],
    );
  }
}

class QuranJourneyCard extends StatelessWidget {
  const QuranJourneyCard(
      {super.key,
      required this.journey,
      required this.level,
      required this.onStart});

  final QuranJourney journey;
  final int level;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    var side = journey.done.length.isEven ? -1.0 : 1.0;
    Widget node(String label, {required bool done}) {
      final left = side < 0;
      side = -side;
      final circle = Raised(
        size: 64,
        fill: done
            ? (HudhudPlay.dark
                ? BerandaColors.tertiaryFixedDim
                : const Color(0xFFFFC244))
            : BerandaColors.surfaceHigh,
        edge: done ? BerandaColors.tertiaryStrong : HudhudPlay.outline,
        child: Icon(done ? Icons.check : Icons.lock_outline,
            size: done ? 28 : 26,
            color: done ? BerandaColors.onTertiaryFixed : HudhudPlay.inkMuted),
      );
      return Opacity(
        opacity: done ? 1 : .75,
        child: Transform.translate(
          offset: Offset(left ? -40 : 40, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              circle,
              const SizedBox(height: 6),
              Text(label,
                  style: _label(12, HudhudPlay.inkMuted,
                      w: done ? FontWeight.w700 : FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    final children = <Widget>[
      for (final d in journey.done) node(d, done: true),
      _CurrentNode(label: journey.currentLabel, onStart: onStart),
    ];
    side = journey.done.length.isEven ? -1.0 : 1.0;
    children.addAll([for (final l in journey.locked) node(l, done: false)]);

    return PlayCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.t('beranda.journey.title'),
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w700, height: 24 / 18)),
              ),
              _Pill(
                text: context.t('akun.level', args: {'level': '$level'}),
                bg: BerandaColors.tertiaryFixed,
                fg: BerandaColors.onTertiaryFixed,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                for (final (i, c) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: 16),
                  c,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentNode extends StatelessWidget {
  const _CurrentNode({required this.label, required this.onStart});
  final String label;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: HudhudPlay.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BerandaColors.primary, width: 2),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: _label(12, BerandaColors.primary, w: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: BerandaColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: Raised(
              size: 80,
              fill: BerandaColors.primaryStrong,
              edge: BerandaColors.primaryEdgeStrong,
              child: const Icon(Icons.menu_book, size: 34, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Row(mainAxisSize: MainAxisSize.min, children: [
            PlayButton(
              label: context.t('beranda.journey.start'),
              uppercase: false,
              height: 42,
              padding: 32,
              labelSize: 14,
              labelWeight: FontWeight.w800,
              fillColor: BerandaColors.primaryStrong,
              edgeColor: BerandaColors.primaryEdgeStrong,
              semanticLabel: context.t('beranda.journey.start_semantics'),
              onPressed: onStart,
            ),
          ]),
        ],
      );
}

// ---------------------------------------------------------------------------
// 7. Akses cepat

class QuickAccessItem {
  const QuickAccessItem(
      this.label, this.icon, this.fill, this.edge, this.fg, this.onTap);
  final String label;
  final IconData icon;
  final Color fill;
  final Color edge;
  final Color fg;
  final VoidCallback onTap;
}

class QuickAccess extends StatelessWidget {
  const QuickAccess({super.key, required this.items});
  final List<QuickAccessItem> items;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('beranda.quick.title'),
              style: HudhudPlay.text(18,
                  weight: FontWeight.w700, height: 24 / 18)),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final (i, item) in items.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: item.label,
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: item.onTap,
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          children: [
                            Raised(
                              size: 56,
                              radius: 16,
                              fill: item.fill,
                              edge: item.edge,
                              child: Icon(item.icon, size: 26, color: item.fg),
                            ),
                            const SizedBox(height: 6),
                            Text(item.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: _label(12, HudhudPlay.ink)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
}

// ---------------------------------------------------------------------------
// 8. Liga

class LeagueCard extends StatelessWidget {
  const LeagueCard({
    super.key,
    required this.message,
    required this.initials,
    required this.onOpen,
  });

  final String message;
  final List<String> initials;
  final VoidCallback onOpen;

  static final _avatarColors = [
    (BerandaColors.primaryFixed, BerandaColors.onPrimaryFixed),
    (BerandaColors.secondaryContainer, BerandaColors.onSecondaryContainer),
    (BerandaColors.tertiaryFixed, BerandaColors.onTertiaryFixed),
    (BerandaColors.primary, Colors.white),
  ];

  @override
  Widget build(BuildContext context) => PlayCard(
        child: Row(
          children: [
            Raised(
              size: 48,
              radius: 12,
              fill: HudhudPlay.dark
                  ? BerandaColors.tertiaryFixedDim
                  : const Color(0xFFFFC244),
              edge: BerandaColors.tertiaryStrong,
              child: Icon(Icons.emoji_events,
                  size: 28, color: BerandaColors.onTertiaryFixed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('beranda.league.title'),
                      style: HudhudPlay.text(16,
                          weight: FontWeight.w800, height: 22 / 16)),
                  const SizedBox(height: 2),
                  Text(message,
                      style: _label(13, HudhudPlay.inkMuted,
                          w: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 28,
                    child: Stack(
                      children: [
                        for (final (i, s) in initials.indexed)
                          Positioned(
                            left: i * 20.0,
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _avatarColors[
                                        (initials.length - 1 == i) ? 3 : i % 3]
                                    .$1,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                              child: Text(s,
                                  style: _label(
                                      12,
                                      _avatarColors[(initials.length - 1 == i)
                                              ? 3
                                              : i % 3]
                                          .$2)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PlayButton(
              label: context.t('beranda.league.open'),
              uppercase: false,
              variant: PlayButtonVariant.secondary,
              height: 40,
              padding: 16,
              labelSize: 12,
              labelWeight: FontWeight.w700,
              onPressed: onOpen,
            ),
          ],
        ),
      );
}

/// Pull-to-refresh bergaya Hudhud (Stitch: pil kapsul di bawah header).
class HudhudPullToRefresh extends StatefulWidget {
  const HudhudPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.initialRefreshing = false,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// Untuk pratinjau/tes: tampilkan langsung status sedang memperbarui.
  final bool initialRefreshing;

  @override
  State<HudhudPullToRefresh> createState() => _HudhudPullToRefreshState();
}

class _HudhudPullToRefreshState extends State<HudhudPullToRefresh>
    with SingleTickerProviderStateMixin {
  static const double _threshold = 64;
  static const double _maxPull = 96;

  late final AnimationController _spin;

  double _pull = 0;
  bool _dragging = false;
  bool _refreshing = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.initialRefreshing) {
      _refreshing = true;
      _pull = _threshold;
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _triggerRefresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _done = false;
      _pull = _threshold;
    });
    _spin.repeat();
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _spin.stop();
        _spin.reset();
        setState(() {
          _refreshing = false;
          _done = true;
        });
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (mounted) {
          setState(() {
            _done = false;
            _pull = 0;
          });
        }
      }
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (_refreshing || _done) return false;

    if (n is ScrollUpdateNotification) {
      if (n.dragDetails != null) {
        _dragging = true;
        final next =
            n.metrics.pixels < 0 ? (-n.metrics.pixels * 0.85) : 0.0;
        final clamped = next.clamp(0.0, _maxPull);
        if (clamped != _pull) setState(() => _pull = clamped);
      } else if (_dragging) {
        _dragging = false;
        if (_pull >= _threshold) {
          _triggerRefresh();
        } else if (_pull > 0) {
          setState(() => _pull = 0);
        }
      }
    } else if (n is OverscrollNotification && n.overscroll < 0) {
      _dragging = true;
      final clamped = (_pull - n.overscroll * 0.55).clamp(0.0, _maxPull);
      if (clamped != _pull) setState(() => _pull = clamped);
    } else if (n is ScrollEndNotification && _dragging) {
      _dragging = false;
      if (_pull >= _threshold) {
        _triggerRefresh();
      } else if (_pull > 0) {
        setState(() => _pull = 0);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final armed = _pull >= _threshold;
    final active = _refreshing || armed;
    final Color bg;
    final Color border;
    final Color fg;
    final String label;

    if (_done) {
      bg = BerandaColors.secondaryFixed.withValues(alpha: .6);
      border = BerandaColors.secondary;
      fg = BerandaColors.secondary;
      label = 'Sudah diperbarui!';
    } else if (_refreshing) {
      bg = BerandaColors.primaryFixed.withValues(alpha: .6);
      border = BerandaColors.primary;
      fg = BerandaColors.primary;
      label = 'Memperbarui jadwal & misi...';
    } else if (armed) {
      bg = BerandaColors.primaryFixed.withValues(alpha: .6);
      border = BerandaColors.primary;
      fg = BerandaColors.primary;
      label = 'Lepas untuk segarkan!';
    } else {
      bg = HudhudPlay.surface;
      border = HudhudPlay.outline;
      fg = HudhudPlay.inkMuted;
      label = 'Tarik untuk segarkan...';
    }

    return Column(
      children: [
        AnimatedContainer(
          duration: _dragging
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          height: _pull,
          clipBehavior: Clip.hardEdge,
          decoration: const BoxDecoration(),
          alignment: Alignment.center,
          child: Opacity(
            opacity: (_pull / 36).clamp(0.0, 1.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _done
                          ? BerandaColors.secondary
                          : BerandaColors.primaryFixed,
                    ),
                    alignment: Alignment.center,
                    child: _done
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : RotationTransition(
                            turns: _refreshing
                                ? _spin
                                : AlwaysStoppedAnimation(_pull / 120),
                            child: Icon(
                              Icons.sync,
                              size: 16,
                              color: active
                                  ? BerandaColors.primary
                                  : BerandaColors.primaryContainer,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _label(12, fg, w: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
