import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/audio/app_audio_service.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Splash Hudhud bertema Stitch (gamified).
///
/// Lencana maskot di tengah layar sama persis dengan splash native
/// (`assets/img/splash/splash_badge.png`, 160 dp, dibuat lewat
/// `flutter_native_splash` di pubspec), jadi saat Flutter mengambil alih tidak
/// ada lompatan: lencana tetap di tempat, lalu nama, tagline dan bilah
/// progres 3D muncul di bawahnya.
class SplashscreenPage extends StatefulWidget {
  const SplashscreenPage({super.key, this.startTasks = true});

  /// `false` di screenshot/test: tanpa audio bismillah dan tanpa pindah
  /// halaman.
  final bool startTasks;

  /// Ukuran lencana; harus sama dengan gambar splash native (640 px @4x).
  static const double badgeSize = 160;
  static const Duration duration = Duration(milliseconds: 2200);

  @override
  State<SplashscreenPage> createState() => _SplashscreenPageState();
}

class _SplashscreenPageState extends State<SplashscreenPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _bounce;
  late final Animation<double> _title;
  late final Animation<double> _tagline;
  late final Animation<double> _bar;
  late final Animation<double> _progress;
  bool _animationStarted = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: SplashscreenPage.duration);
    Animation<double> interval(double a, double b, Curve curve) =>
        CurvedAnimation(
            parent: _controller, curve: Interval(a, b, curve: curve));
    _bounce = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1, end: 1.06), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.06, end: 1), weight: 1),
    ]).animate(interval(0.05, 0.3, Curves.easeInOut));
    _title = interval(0.12, 0.4, Curves.easeOutCubic);
    _tagline = interval(0.2, 0.48, Curves.easeOutCubic);
    _bar = interval(0.25, 0.45, Curves.easeOut);
    _progress = interval(0.25, 0.95, Curves.easeInOutCubic);
    if (widget.startTasks) {
      AppAudioService.playBismillah();
      _checkRedirect();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationStarted) return;
    _animationStarted = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _checkRedirect() async {
    await Future.delayed(SplashscreenPage.duration);
    if (!mounted) return;
    context.go(PreferencesService.onboardingCompleted
        ? AppRoutes.home
        : AppRoutes.onboarding);
  }

  Widget _rise(Animation<double> a, Widget child) => AnimatedBuilder(
        animation: a,
        builder: (context, child) => Opacity(
          opacity: a.value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - a.value)),
            child: child,
          ),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    const half = SplashscreenPage.badgeSize / 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: HudhudPlay.background,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: HudhudPlay.background,
        body: Semantics(
          container: true,
          label: i18n('lainnya.hudhud_teman_ibadah_setiap_hari'),
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, c) {
                final centerY = c.maxHeight / 2;
                final bottomInset = MediaQuery.paddingOf(context).bottom;
                return Stack(
                  children: [
                    // Lencana: posisi & ukuran sama dengan splash native.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: centerY - half,
                      child: Center(
                        child: ScaleTransition(
                          scale: _bounce,
                          child: Image.asset(
                            'assets/img/splash/splash_badge.png',
                            width: SplashscreenPage.badgeSize,
                            height: SplashscreenPage.badgeSize,
                            filterQuality: FilterQuality.high,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 24,
                      right: 24,
                      top: centerY + half + 24,
                      child: Column(
                        children: [
                          _rise(
                            _title,
                            Text(
                              'Hudhud',
                              textAlign: TextAlign.center,
                              style: HudhudPlay.text(36,
                                  weight: FontWeight.w800, height: 1.1),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _rise(
                            _tagline,
                            Text(
                              i18n('lainnya.teman_ibadah_setiap_hari'),
                              textAlign: TextAlign.center,
                              style: HudhudPlay.text(15,
                                  weight: FontWeight.w600,
                                  color: HudhudPlay.inkMuted,
                                  height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: bottomInset + 56,
                      child: FadeTransition(
                        opacity: _bar,
                        child: Center(
                          child: AnimatedBuilder(
                            animation: _progress,
                            builder: (context, _) =>
                                _ProgressPill(value: _progress.value),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Bilah progres pil 3D gaya Stitch: track putih berbingkai 2px, isi
/// terracotta dengan tepi bawah gelap.
class _ProgressPill extends StatelessWidget {
  const _ProgressPill({required this.value});

  final double value;

  static const double width = 168;
  static const double height = 20;

  @override
  Widget build(BuildContext context) {
    // Isi: lebar track dikurangi bingkai 2px dan padding 2px di tiap sisi.
    const inner = width - 8;
    const face = height - 8;
    final fill = (inner * value).clamp(face, inner).toDouble();
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: HudhudPlay.card,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: HudhudPlay.outline, width: 2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: fill,
          height: face,
          padding: const EdgeInsets.only(bottom: 3),
          decoration: BoxDecoration(
            color: HudhudPlay.primaryEdge,
            borderRadius: BorderRadius.circular(face),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: HudhudPlay.primary,
              borderRadius: BorderRadius.circular(face),
            ),
          ),
        ),
      ),
    );
  }
}
