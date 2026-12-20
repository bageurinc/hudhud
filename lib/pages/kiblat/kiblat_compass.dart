import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:masjid_app/components/hudhud_play.dart';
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
    if (heading == null) {
      if (oldWidget.heading != null) {
        _target = 0;
        _drawn.value = 0;
      }
    } else if (heading != oldWidget.heading) {
      // Tambahkan selisih terpendek ke sudut yang sedang digambar — bukan
      // mengganti nilainya — supaya lintasannya pendek dan tetap mulus saat
      // sensor mengirim 359.6 lalu 0.4.
      _target = _drawn.value + shortestAngleDelta(_drawn.value, heading);
      if (!_ticker.isActive) {
        _lastTick = Duration.zero;
        _ticker.start();
      }
    }

    if (_isAligned && !_ticker.isActive) {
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
          // Stitch: lingkar 256 dp, padding 12 → piringan 232 dp.
          final dial = size * 232 / 256;
          return Stack(
            alignment: Alignment.center,
            children: [
              // Lingkar luar mint (menyala saat tepat menghadap kiblat).
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(
                      BerandaColors.secondaryFixed,
                      BerandaColors.secondaryFixedDim,
                      aligned ? _glow.value * .5 : 0),
                  border: Border.all(
                      color: BerandaColors.secondary.withValues(alpha: .4),
                      width: 2),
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
                        alignment: const Alignment(0, -0.96),
                        child: Transform.rotate(
                          angle: -(widget.qiblaBearing - heading) * _degToRad,
                          child: const _Kaaba(size: 32),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Maskot di tengah (medali 96 dp).
              Container(
                width: dial * 96 / 232,
                height: dial * 96 / 232,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BerandaColors.surfaceLow,
                  border: Border.all(color: HudhudPlay.outline, width: 2),
                ),
                padding: const EdgeInsets.all(6),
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

/// Lencana Ka'bah di ujung jarum (32 dp, tepi emas).
class _Kaaba extends StatelessWidget {
  const _Kaaba({required this.size});
  final double size;

  static const _gold = Color(0xFFFFC244);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C19),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: _gold, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5.5),
          child: Stack(
            children: [
              Positioned(
                top: size * 0.2,
                left: 0,
                right: 0,
                height: size * 0.13,
                child: const ColoredBox(color: _gold),
              ),
              Positioned(
                bottom: size * 0.1,
                right: size * 0.22,
                width: size * 0.18,
                height: size * 0.28,
                child: Container(
                  decoration: const BoxDecoration(
                    color: _gold,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(2)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Piringan kompas: bingkai 4 dp, garis tiap 45° dan huruf N/E/S/W yang
/// tetap tegak saat piringan berputar.
class _DialPainter extends CustomPainter {
  _DialPainter({required this.heading});
  final double heading;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(center, radius, Paint()..color = HudhudPlay.surface);
    canvas.drawCircle(
        center,
        radius - 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = HudhudPlay.outline);

    // Bidang gambar di dalam bingkai (Stitch: viewBox 200 → radius 100).
    final r = radius - 4;
    final k = r / 100;
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var deg = 0; deg < 360; deg += 45) {
      final a = deg * _degToRad - math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final cardinal = deg % 90 == 0;
      tick
        ..color = cardinal ? HudhudPlay.inkMuted : HudhudPlay.outline
        ..strokeWidth = (cardinal ? 2.5 : 2) * k;
      canvas.drawLine(center + dir * (r * .82),
          center + dir * (r * (cardinal ? .94 : .933)), tick);
    }

    const labels = {0: 'N', 90: 'E', 180: 'S', 270: 'W'};
    labels.forEach((deg, text) {
      final a = deg * _degToRad - math.pi / 2;
      final pos = center + Offset(math.cos(a), math.sin(a)) * (r * .75);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'NunitoSans',
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w800,
            color: deg == 0 ? BerandaColors.primary : HudhudPlay.inkMuted,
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
  bool shouldRepaint(_DialPainter old) => true; // warna mengikuti tema
}

/// Garis kiblat terakota dari tepi maskot ke lencana Ka'bah di ujung.
class _NeedlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;
    canvas.drawLine(
      c - Offset(0, r * .43),
      c - Offset(0, r * .84),
      Paint()
        ..color = BerandaColors.primary
        ..strokeWidth = 3.5 * r / 100
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_NeedlePainter old) => true;
}
