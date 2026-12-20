import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/providers/auth_provider.dart';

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
          : 'Belum berhasil. Periksa koneksi lalu coba lagi.');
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
      ..showSnackBar(SnackBar(content: Text('$what segera hadir.')));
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
                          semanticLabel: 'Kembali',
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
                                ? 'Yuk mulai perjalananmu!'
                                : 'Yuk lanjutkan streak-mu!'),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _OrDivider(
                        label: _isDaftar
                            ? 'atau daftar dengan'
                            : 'atau masuk dengan'),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: PlayButton(
                            label: 'Google',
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
                            label: 'Apple',
                            uppercase: false,
                            labelSize: 15,
                            labelWeight: FontWeight.w700,
                            height: 50,
                            variant: PlayButtonVariant.secondary,
                            leading: const Icon(Icons.apple,
                                color: HudhudPlay.ink, size: 20),
                            onPressed: loading
                                ? null
                                : () => _soon('Masuk dengan Apple'),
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
                          const TextSpan(
                              text: 'Dengan melanjutkan, kamu menyetujui '),
                          TextSpan(
                            text: 'Ketentuan & Kebijakan Privasi',
                            style: HudhudPlay.text(12,
                                weight: FontWeight.w800,
                                color: HudhudPlay.primaryEdge,
                                letterSpacing: 0.3,
                                decoration: TextDecoration.underline),
                          ),
                          const TextSpan(text: ' Hudhud.'),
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
            _PlayField(
              label: 'Nama',
              hint: 'Nama panggilanmu',
              icon: LucideIcons.user,
              controller: _name,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 14),
          ],
          _PlayField(
            label: 'Email',
            hint: 'nama@email.com',
            icon: LucideIcons.mail,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: (v) {
              final s = v?.trim() ?? '';
              if (s.isEmpty) return 'Email wajib diisi';
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s)) {
                return 'Format email belum benar';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          _PlayField(
            label: 'Kata sandi',
            hint: _isDaftar ? 'Minimal 8 karakter' : '••••••••',
            icon: LucideIcons.lock,
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitEmail(),
            autofillHints: [
              _isDaftar ? AutofillHints.newPassword : AutofillHints.password
            ],
            suffix: IconButton(
              tooltip:
                  _obscure ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                  color: HudhudPlay.inkMuted, size: 24),
            ),
            validator: (v) {
              final s = v ?? '';
              if (s.isEmpty) return 'Kata sandi wajib diisi';
              if (_isDaftar && s.length < 8) {
                return 'Kata sandi minimal 8 karakter';
              }
              return null;
            },
          ),
          if (!_isDaftar) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _soon('Atur ulang kata sandi'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(48, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Lupa kata sandi?',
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
            label: _isDaftar ? 'Daftar' : 'Masuk',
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
        tab(AuthMode.masuk, 'Masuk'),
        tab(AuthMode.daftar, 'Daftar'),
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

class _PlayField extends StatelessWidget {
  const _PlayField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
    this.autofillHints,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(HudhudPlay.radiusInput),
          borderSide: BorderSide(color: c, width: 2),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                HudhudPlay.text(14, weight: FontWeight.w700, height: 18 / 14)),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          validator: validator,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          style: HudhudPlay.text(14),
          cursorColor: HudhudPlay.primary,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: HudhudPlay.card,
            hintText: hint,
            hintStyle: HudhudPlay.text(14, color: HudhudPlay.hint),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 10),
              child: Icon(icon, color: HudhudPlay.inkMuted, size: 24),
            ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 48, minHeight: 44),
            suffixIcon: suffix,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            enabledBorder: border(HudhudPlay.outline),
            focusedBorder: border(HudhudPlay.focus),
            errorBorder: border(HudhudPlay.danger),
            focusedErrorBorder: border(HudhudPlay.danger),
            errorStyle: HudhudPlay.text(13, color: HudhudPlay.danger),
          ),
        ),
      ],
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
            Text('Coba tanpa akun',
                style: HudhudPlay.text(18,
                    weight: FontWeight.w700, height: 24 / 18)),
            const SizedBox(height: 2),
            Text('Progresmu tersimpan di perangkat ini',
                style: HudhudPlay.text(14,
                    color: HudhudPlay.inkMuted, height: 20 / 14)),
            const SizedBox(height: 8),
            PlayButton(
              label: 'Lanjut sebagai tamu',
              height: 48,
              variant: PlayButtonVariant.secondary,
              onPressed: onPressed,
            ),
          ],
        ),
      );
}
