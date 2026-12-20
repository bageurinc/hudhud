import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/play_field.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

enum AuthMode { masuk, daftar }

/// Masuk / Daftar (Stitch: "Hudhud - Masuk/Daftar").
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key, this.initialMode = AuthMode.masuk});

  final AuthMode initialMode;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late AuthMode _mode = widget.initialMode;
  bool _obscure = true;
  String? _error;

  bool get _isDaftar => _mode == AuthMode.daftar;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _setMode(AuthMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _error = null;
    });
    _formKey.currentState?.reset();
  }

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

  void _submitEmail() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = ref.read(authNotifierProvider.notifier);
    _run(() => _isDaftar
        ? auth.registerEmail(
            name: _name.text, email: _email.text, password: _password.text)
        : auth.loginEmail(email: _email.text, password: _password.text));
  }

  void _soon(String what) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content:
              Text(i18n('lainnya.segera_hadir', args: {'what': '$what'}))));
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
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PlayButton.circle(
                          icon: const Icon(LucideIcons.arrowLeft,
                              color: HudhudPlay.ink, size: 24),
                          semanticLabel: i18n('lainnya.kembali'),
                          onPressed: _back,
                        ),
                        const Spacer(),
                        _ModeSwitch(mode: _mode, onChanged: _setMode),
                      ],
                    ),
                    const SizedBox(height: 36),
                    Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 68),
                          child: _formCard(loading),
                        ),
                        _MascotHeader(
                            message: _isDaftar
                                ? i18n('lainnya.yuk_mulai_perjalananmu')
                                : i18n('lainnya.yuk_lanjutkan_streak_mu')),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _OrDivider(
                        label: _isDaftar
                            ? i18n('lainnya.atau_daftar_dengan')
                            : i18n('lainnya.atau_masuk_dengan')),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: PlayButton(
                            label: i18n('lainnya.google'),
                            uppercase: false,
                            labelSize: 15,
                            labelWeight: FontWeight.w700,
                            height: 50,
                            variant: PlayButtonVariant.secondary,
                            leading: Image.asset('assets/img/google.png',
                                width: 22, height: 22),
                            onPressed: loading
                                ? null
                                : () => _run(() => ref
                                    .read(authNotifierProvider.notifier)
                                    .loginGoogle()),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: PlayButton(
                            label: i18n('lainnya.apple'),
                            uppercase: false,
                            labelSize: 15,
                            labelWeight: FontWeight.w700,
                            height: 50,
                            variant: PlayButtonVariant.secondary,
                            leading: const Icon(Icons.apple,
                                color: HudhudPlay.ink, size: 20),
                            onPressed: loading
                                ? null
                                : () =>
                                    _soon(i18n('lainnya.masuk_dengan_apple')),
                          ),
                        ),
                      ],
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
      ),
    );
  }

  Widget _formCard(bool loading) {
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isDaftar) ...[
            PlayField(
              label: i18n('lainnya.nama'),
              hint: i18n('lainnya.nama_panggilanmu'),
              icon: LucideIcons.user,
              controller: _name,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? i18n('lainnya.nama_wajib_diisi')
                  : null,
            ),
            const SizedBox(height: 14),
          ],
          PlayField(
            label: i18n('lainnya.email'),
            hint: i18n('lainnya.nama_email_com'),
            icon: LucideIcons.mail,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: (v) {
              final s = v?.trim() ?? '';
              if (s.isEmpty) return i18n('lainnya.email_wajib_diisi');
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s)) {
                return i18n('lainnya.format_email_belum_benar');
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          PlayField(
            label: i18n('lainnya.kata_sandi'),
            hint: _isDaftar ? i18n('lainnya.minimal_8_karakter') : '••••••••',
            icon: LucideIcons.lock,
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitEmail(),
            autofillHints: [
              _isDaftar ? AutofillHints.newPassword : AutofillHints.password
            ],
            suffix: IconButton(
              tooltip: _obscure
                  ? i18n('lainnya.tampilkan_kata_sandi')
                  : i18n('lainnya.sembunyikan_kata_sandi'),
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                  color: HudhudPlay.inkMuted, size: 24),
            ),
            validator: (v) {
              final s = v ?? '';
              if (s.isEmpty) return i18n('lainnya.kata_sandi_wajib_diisi');
              if (_isDaftar && s.length < 8) {
                return i18n('lainnya.kata_sandi_minimal_8_karakter');
              }
              return null;
            },
          ),
          if (!_isDaftar) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _soon(i18n('lainnya.atur_ulang_kata_sandi')),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(48, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(i18n('lainnya.lupa_kata_sandi'),
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w700,
                        color: HudhudPlay.primary,
                        letterSpacing: 0.3)),
              ),
            ),
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 24),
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
                  const Icon(LucideIcons.circleAlert,
                      color: HudhudPlay.danger, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_error!,
                        style: HudhudPlay.text(14, color: HudhudPlay.danger)),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
          ],
          PlayButton(
            label: _isDaftar ? i18n('lainnya.daftar') : i18n('lainnya.masuk'),
            height: 54,
            outlinedPrimary: true,
            loading: loading,
            onPressed: _submitEmail,
          ),
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});
  final AuthMode mode;
  final ValueChanged<AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(AuthMode m, String label) {
      final active = m == mode;
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(m),
            child: Container(
              alignment: Alignment.center,
              decoration: active
                  ? BoxDecoration(
                      color: HudhudPlay.primary,
                      borderRadius: BorderRadius.circular(99),
                      border: const Border(
                        bottom:
                            BorderSide(color: HudhudPlay.primaryEdge, width: 2),
                      ),
                    )
                  : null,
              child: Text(label,
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w700,
                      color: active ? Colors.white : HudhudPlay.inkMuted)),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 230,
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: HudhudPlay.card,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: HudhudPlay.outline, width: 2),
      ),
      child: Row(children: [
        tab(AuthMode.masuk, i18n('lainnya.masuk')),
        tab(AuthMode.daftar, i18n('lainnya.daftar')),
      ]),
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

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Expanded(
              child: Divider(color: HudhudPlay.outline, thickness: 2)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(label,
                style: HudhudPlay.text(12, color: HudhudPlay.inkMuted)),
          ),
          const Expanded(
              child: Divider(color: HudhudPlay.outline, thickness: 2)),
        ],
      );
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
