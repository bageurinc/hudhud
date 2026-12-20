// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render SplashscreenPage ke PNG (390x844 pt, 2x): frame pertama (harus sama
// dengan splash native) dan frame akhir. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/splash_screen_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/splash_*.png
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/pages/splashscreen/splashscreen_page.dart';

Future<void> _loadFonts() async {
  final loader = FontLoader('NunitoSans');
  for (final w in [400, 500, 600, 700, 800]) {
    loader.addFont(rootBundle.load('assets/fonts/NunitoSans-$w.ttf'));
  }
  await loader.load();
}

Future<void> _shot(WidgetTester tester, Duration at, String name) async {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        fontFamily: 'NunitoSans',
        useMaterial3: true,
        brightness: shotBrightness),
    home: const RepaintBoundary(
      key: ValueKey('shot'),
      child: SplashscreenPage(startTasks: false),
    ),
  ));
  await tester.runAsync(() async {
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el);
    }
  });
  await tester.pump();
  await tester.pump(at);
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('splash awal', (t) async {
    await _shot(t, Duration.zero, 'splash_awal');
  });

  testWidgets('splash tengah', (t) async {
    await _shot(t, const Duration(milliseconds: 1100), 'splash_tengah');
  });

  testWidgets('splash akhir', (t) async {
    await _shot(t, SplashscreenPage.duration, 'splash_akhir');
  });
}
