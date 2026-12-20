import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:masjid_app/components/hudhud_play.dart';

/// Menyamakan token warna statis ([HudhudPlay], `BerandaColors`) dengan
/// kecerahan tema aktif. Dipasang di `MaterialApp.builder`, jadi semua
/// halaman ada di bawahnya.
///
/// Token dibaca lewat getter statis, bukan `Theme.of`, sehingga widget tidak
/// otomatis membangun ulang saat tema berganti. Karena itu, saat kecerahan
/// berubah, seluruh subtree ditandai perlu dibangun ulang (state halaman
/// tetap utuh).
class HudhudThemeScope extends StatefulWidget {
  const HudhudThemeScope({super.key, required this.child});

  final Widget child;

  @override
  State<HudhudThemeScope> createState() => _HudhudThemeScopeState();
}

class _HudhudThemeScopeState extends State<HudhudThemeScope> {
  bool? _dark;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    HudhudPlay.dark = dark;
    if (_dark != null && _dark != dark) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void rebuild(Element el) {
          el.markNeedsBuild();
          el.visitChildren(rebuild);
        }

        (context as Element).visitChildren(rebuild);
      });
    }
    _dark = dark;
  }

  @override
  Widget build(BuildContext context) {
    final dark = _dark ?? false;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: HudhudPlay.background,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
      child: widget.child,
    );
  }
}
