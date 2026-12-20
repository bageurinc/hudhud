import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/providers/theme_mode_provider.dart';
import 'package:masjid_app/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => HudhudPlay.dark = false);

  test('pilihan tema dibaca dan disimpan di prefs', () async {
    SharedPreferences.setMockInitialValues({'hh_theme_mode': 'system'});
    await PreferencesService.init();
    final n = ThemeModeNotifier();
    expect(n.state, ThemeMode.system);
    n.set(ThemeMode.dark);
    expect(PreferencesService.themeMode, 'dark');
    expect(ThemeModeNotifier.parse('apa saja'), ThemeMode.light);
  });

  test('token warna mengikuti HudhudPlay.dark', () {
    HudhudPlay.dark = false;
    final lightBg = HudhudPlay.background;
    final lightInk = HudhudPlay.ink;
    HudhudPlay.dark = true;
    expect(HudhudPlay.background, isNot(lightBg));
    expect(HudhudPlay.ink, isNot(lightInk));
    // Teks terang di atas latar gelap.
    expect(HudhudPlay.background.computeLuminance(), lessThan(0.05));
    expect(HudhudPlay.ink.computeLuminance(), greaterThan(0.6));
    // Isi tombol berteks putih tetap gelap di kedua tema.
    expect(BerandaColors.primaryStrong.computeLuminance(), lessThan(0.2));
  });

  testWidgets('darkTheme berkecerahan gelap', (tester) async {
    late ThemeData dark;
    await tester.pumpWidget(Builder(builder: (context) {
      dark = darkTheme(context);
      return const SizedBox();
    }));
    expect(dark.brightness, Brightness.dark);
    expect(dark.scaffoldBackgroundColor.computeLuminance(), lessThan(0.05));
  });
}
