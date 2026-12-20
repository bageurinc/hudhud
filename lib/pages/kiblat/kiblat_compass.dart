import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/kiblat/kiblat_math.dart';

const double _degToRad = math.pi / 180;

/// Kompas arah kiblat.
///
/// [heading] adalah arah hadap perangkat dalam derajat (0 = utara sejati).
/// Kalau `null` — kompas perangkat belum atau tidak tersedia — piringan diam
/// menghadap utara dan jarum tetap menunjukkan derajat kiblat yang sebenarnya.
class KiblatCompass extends StatefulWidget {
  const KiblatCompass({
    super.key,
    required this.qiblaBearing,
    required this.heading,
    this.alignedWithin = 5,
  });

  final double qiblaBearing;
  final double? heading;

  /// Toleransi selisih (derajat) yang masih dianggap tepat menghadap kiblat.
  final double alignedWithin;

  @override
  State<KiblatCompass> createState() => _KiblatCompassState();
}

class _KiblatCompassState extends State<KiblatCompass>
    with SingleTickerProviderStateMixin {
  /// Sudut yang benar-benar digambar, selalu dianimasikan menuju [_target].
  /// Nilai sensor digambar mentah-mentah akan terlihat bergetar.
  final ValueNotifier<double> _drawn = ValueNotifier<double>(0);

  /// Fase denyut kilau saat jarum sudah tepat menghadap kiblat (0..1).
  final ValueNotifier<double> _glow = ValueNotifier<double>(0);

  late final Listenable _repaint = Listenable.merge([_drawn, _glow]);
  late final Ticker _ticker;

  double _target = 0;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _target = widget.heading ?? 0;
    _drawn.value = _target;
    if (widget.heading != null) _ticker.start();
  }

  @override
  void didUpdateWidget(covariant KiblatCompass oldWidget) {
    super.didUpdateWidget(oldWidget);
    final heading = widget.heading;
    if (heading == null || heading == oldWidget.heading) return;

    // Tambahkan selisih terpendek ke sudut yang sedang digambar — bukan
    // mengganti nilainya — supaya lintasannya pendek dan tetap mulus saat
    // sensor mengirim 359.6 lalu 0.4.
    _target = _drawn.value + shortestAngleDelta(_drawn.value, heading);
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _drawn.dispose();
    _glow.dispose();
    super.dispose();
  }

  bool get _isAligned =>
      shortestAngleDelta(_drawn.value, widget.qiblaBearing).abs() <=
      widget.alignedWithin;

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;

    if (dt > 0) {
      final diff = _target - _drawn.value;
      if (diff.abs() < 0.05) {
        _drawn.value = _target;
      } else {
        // Peluruhan eksponensial: hasilnya sama di layar 60Hz maupun 120Hz.
        _drawn.value += diff * (1 - math.exp(-dt * 9));
      }
    }

    // Denyut kilau hanya jalan saat jarum sudah tepat; di luar itu ticker
    // dimatikan supaya halaman diam tidak membuang frame.
    if (_isAligned) {
      _glow.value =
          0.5 + 0.5 * math.sin(elapsed.inMilliseconds / 1500 * 2 * math.pi);
    } else {
      _glow.value = 0;
      if ((_target - _drawn.value).abs() < 0.05) _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repaint,
      builder: (context, _) {
        final heading = _drawn.value;
        final aligned = _isAligned;
        return LayoutBuilder(builder: (context, c) {
          final size = c.biggest.shortestSide;
          final dial = size * 0.86;
          return Stack(
            alignment: Alignment.center,
            children: [
              // Lingkar luar teal (menyala saat tepat menghadap kiblat).
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(const Color(0xFFC9F4EA),
                      const Color(0xFFA6EFDF), aligned ? _glow.value : 0),
                ),
              ),
              // Piringan mata angin berputar berlawanan arah hadap perangkat.
              SizedBox.square(
                dimension: dial,
                child: Transform.rotate(
                  angle: -heading * _degToRad,
                  child: CustomPaint(painter: _DialPainter(heading: heading)),
                ),
              ),
              // Jarum kiblat: sudut sebenarnya dikurangi arah hadap perangkat.
              SizedBox.square(
                dimension: dial,
                child: Transform.rotate(
                  angle: (widget.qiblaBearing - heading) * _degToRad,
                  child: Stack(
                    children: [
                      Positioned.fill(
                          child: CustomPaint(painter: _NeedlePainter())),
                      Align(
                        alignment: const Alignment(0, -0.66),
                        child: Transform.rotate(
                          angle: -(widget.qiblaBearing - heading) * _degToRad,
                          child: _Kaaba(size: dial * 0.11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Maskot di tengah.
              Container(
                width: dial * 0.4,
                height: dial * 0.4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BerandaColors.surfaceLow,
                  border: Border.all(color: const Color(0xFFDDC0B9), width: 3),
                ),
                padding: EdgeInsets.all(dial * 0.025),
                child: ClipOval(
                  child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                      fit: BoxFit.cover),
                ),
              ),
            ],
          );
        });
      },
    );
  }
}

/// Ikon Ka'bah kecil di ujung jarum.
class _Kaaba extends StatelessWidget {
  const _Kaaba({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF201A18),
          borderRadius: BorderRadius.circular(size * 0.22),
          border: Border.all(color: const Color(0xFFF9BD3D), width: 2.5),
        ),
        alignment: const Alignment(0, -0.2),
        child: Container(
          width: size * 0.55,
          height: size * 0.14,
          decoration: BoxDecoration(
            color: const Color(0xFFF9BD3D),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );
}

/// Piringan kompas: bingkai, garis tiap 30°, dan huruf N/E/S/W yang tetap
/// tegak saat piringan berputar.
class _DialPainter extends CustomPainter {
  _DialPainter({required this.heading});
  final double heading;

  static const _outline = Color(0xFFDDC0B9);
  static const _ink = Color(0xFF56423D);
  static const _primary = Color(0xFF9D3E21);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(center, radius, Paint()..color = Colors.white);
    canvas.drawCircle(
        center,
        radius - 4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = _outline);

    final tick = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    for (var deg = 0; deg < 360; deg += 30) {
      final a = deg * _degToRad - math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final cardinal = deg % 90 == 0;
      final outer = radius - (cardinal ? 2 : 14);
      final inner = radius - (cardinal ? 26 : 30);
      tick.color = cardinal ? (deg == 0 ? _ink : _ink) : _outline;
      canvas.drawLine(center + dir * inner, center + dir * outer, tick);
    }

    const labels = {0: 'N', 90: 'E', 180: 'S', 270: 'W'};
    labels.forEach((deg, text) {
      final a = deg * _degToRad - math.pi / 2;
      final pos = center + Offset(math.cos(a), math.sin(a)) * (radius - 44);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'NunitoSans',
            fontSize: radius * 0.13,
            fontWeight: FontWeight.w800,
            color: deg == 0 ? _primary : _ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(heading * _degToRad);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    });
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.heading != heading;
}

/// Jarum terakota dari tengah ke arah kiblat (ke atas sebelum diputar).
class _NeedlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawLine(
      c,
      c - Offset(0, r * 0.62),
      Paint()
        ..color = const Color(0xFFBD5537)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_NeedlePainter old) => false;
}
