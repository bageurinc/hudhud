// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render halaman Onboarding & Masuk/Daftar ke PNG (390 pt lebar, 2x) untuk
// dibandingkan dengan desain Stitch. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/auth_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/*.png
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/auth/auth_page.dart';
import 'package:masjid_app/pages/onboarding/onboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> assets) async {
    final loader = FontLoader(name);
    for (final a in assets) {
      loader.addFont(rootBundle.load(a));
    }
    await loader.load();
  }

  await family('NunitoSans', [
    for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NunitoSans-$w.ttf'
  ]);
  await family('Roboto', ['assets/fonts/Roboto-Regular.ttf']);
  await family('packages/lucide_icons_flutter/Lucide',
      ['packages/lucide_icons_flutter/assets/lucide.ttf']);
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons =
      File('${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _shot(WidgetTester tester, Widget page, Size size, String name,
    {Future<void> Function()? act}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'NunitoSans',
          useMaterial3: true,
          brightness: shotBrightness),
      home: RepaintBoundary(key: const ValueKey('shot'), child: page),
    ),
  ));
  await tester.runAsync(() async {
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el);
    }
    for (final el in find.byType(DecoratedBox).evaluate()) {
      final d = (el.widget as DecoratedBox).decoration;
      if (d is BoxDecoration && d.image != null) {
        await precacheImage(d.image!.image, el);
      }
    }
    for (final el in find.byType(Container).evaluate()) {
      final d = (el.widget as Container).decoration;
      if (d is BoxDecoration && d.image != null) {
        await precacheImage(d.image!.image, el);
      }
    }
  });
  await tester.pumpAndSettle();
  if (act != null) await act();
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('onboarding', (t) async {
    await _shot(t, const OnboardPage(), const Size(390, 1096), 'onboarding');
  });

  testWidgets('masuk', (t) async {
    await _shot(t, const AuthPage(), const Size(390, 884), 'masuk');
  });

  testWidgets('daftar', (t) async {
    await _shot(t, const AuthPage(initialMode: AuthMode.daftar),
        const Size(390, 960), 'daftar');
  });
}
