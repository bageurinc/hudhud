// ignore_for_file: invalid_use_of_visible_for_testing_member
// Layar Kuis Harian ke PNG (390 pt, 2x): soal, umpan balik salah, hasil.
//   fvm flutter test tool/screenshots/kuis_screens_test.dart --update-goldens
// Gelap: HH_THEME=dark. Hasil: tool/screenshots/out/kuis_{soal,salah,hasil}.png
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/quiz/quiz.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/kuis/kuis_page.dart';
import 'package:masjid_app/providers/kuis_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_theme.dart';

Future<void> _loadFonts() async {
  final loader = FontLoader('NunitoSans');
  for (final w in [400, 500, 600, 700, 800]) {
    loader.addFont(rootBundle.load('assets/fonts/NunitoSans-$w.ttf'));
  }
  await loader.load();
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons =
      File('${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

List<QuizQuestion> _qs() => [
      QuizQuestion.fromMap({
        'id': 1,
        'kategori': 'quran',
        'pertanyaan': "Surah terpanjang dalam Al-Qur'an adalah...",
        'opsi': ['Ali Imran', 'An-Nisa', 'Al-Baqarah', 'Al-Maidah'],
        'benar': 2,
        'penjelasan': 'Al-Baqarah memiliki 286 ayat.',
      }),
      QuizQuestion.fromMap({
        'id': 2,
        'kategori': 'sholat',
        'pertanyaan': 'Sholat Maghrib berjumlah berapa rakaat?',
        'opsi': ['2', '3', '4', '5'],
        'benar': 1,
        'penjelasan': 'Sholat Maghrib tiga rakaat.',
      }),
    ];

Future<void> _pumpShot(WidgetTester t, String name) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('kuis', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [kuisHarianProvider.overrideWith((ref) async => _qs())],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            fontFamily: 'NunitoSans',
            useMaterial3: true,
            brightness: shotBrightness),
        home: const RepaintBoundary(
            key: ValueKey('shot'), child: KuisPage()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('kuis-opsi-0')));
    await tester.pump();
    await _pumpShot(tester, 'kuis_soal');
    await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
    await _pumpShot(tester, 'kuis_salah');
    await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('kuis-opsi-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
    await _pumpShot(tester, 'kuis_hasil');
  });
}
