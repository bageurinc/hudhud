import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Masuk dengan Google (opsional) atau lanjut sebagai tamu (Stitch: "Hudhud - Masuk/Daftar").
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    await action();
    if (!mounted) return;
    final state = ref.read(authNotifierProvider);
    if (state.hasError) {
      final e = state.error;
      setState(() => _error = e is AppException
          ? e.message
          : i18n('lainnya.belum_berhasil_periksa_koneksi_lalu'));
    } else if (state.valueOrNull != null) {
      context.go(AppRoutes.home);
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.onboarding);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authNotifierProvider).isLoading;
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PlayButton.circle(
                        icon: Icon(LucideIcons.arrowLeft,
                            color: HudhudPlay.ink, size: 24),
                        semanticLabel: i18n('lainnya.kembali'),
                        onPressed: _back,
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),
                  _MascotHeader(
                      message: i18n('lainnya.yuk_lanjutkan_streak_mu')),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HudhudPlay.dangerSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          Icon(LucideIcons.circleAlert,
                              color: HudhudPlay.danger, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_error!,
                                style: HudhudPlay.text(14,
                                    color: HudhudPlay.danger)),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  PlayButton(
                    label: i18n('lainnya.masuk_dengan_google'),
                    uppercase: false,
                    labelSize: 15,
                    labelWeight: FontWeight.w700,
                    height: 54,
                    variant: PlayButtonVariant.secondary,
                    loading: loading,
                    leading: Image.asset('assets/img/google.png',
                        width: 22, height: 22),
                    onPressed: loading
                        ? null
                        : () => _run(() => ref
                            .read(authNotifierProvider.notifier)
                            .loginGoogle()),
                  ),
                  const SizedBox(height: 24),
                  _GuestCard(
                    onPressed: loading
                        ? null
                        : () => _run(() => ref
                            .read(authNotifierProvider.notifier)
                            .loginGuest()),
                  ),
                  const SizedBox(height: 52),
                  Text.rich(
                    TextSpan(
                      style: HudhudPlay.text(12,
                          color: HudhudPlay.inkMuted, height: 16 / 12),
                      children: [
                        TextSpan(
                            text: i18n(
                                'lainnya.dengan_melanjutkan_kamu_menyetujui')),
                        TextSpan(
                          text: i18n('lainnya.ketentuan_kebijakan_privasi'),
                          style: HudhudPlay.text(12,
                              weight: FontWeight.w800,
                              color: HudhudPlay.primaryEdge,
                              letterSpacing: 0.3,
                              decoration: TextDecoration.underline),
                        ),
                        TextSpan(text: i18n('lainnya.hudhud_2')),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar maskot yang "duduk" di atas kartu, dengan gelembung sapaan.
class _MascotHeader extends StatelessWidget {
  const _MascotHeader({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 68,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 32,
            top: 0,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFBF3F0),
                border: Border.all(color: HudhudPlay.outline, width: 2),
                image: const DecorationImage(
                  image: AssetImage('assets/img/hudhud/mascot_avatar.png'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Positioned(
            left: 120,
            right: 12,
            top: 26,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: HudhudPlay.card,
                  border: Border.all(color: HudhudPlay.outline, width: 2),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                    bottomRight: Radius.circular(12),
                    bottomLeft: Radius.circular(2),
                  ),
                ),
                child: Text(message,
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w700, height: 20 / 14)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(i18n('lainnya.coba_tanpa_akun'),
                style: HudhudPlay.text(18,
                    weight: FontWeight.w700, height: 24 / 18)),
            const SizedBox(height: 2),
            Text(i18n('lainnya.progresmu_tersimpan_di_perangkat_ini'),
                style: HudhudPlay.text(14,
                    color: HudhudPlay.inkMuted, height: 20 / 14)),
            const SizedBox(height: 8),
            PlayButton(
              label: i18n('lainnya.lanjut_sebagai_tamu'),
              height: 48,
              variant: PlayButtonVariant.secondary,
              onPressed: onPressed,
            ),
          ],
        ),
      );
}
