// Render lembar "Cari ayat" (Al-Qur'an → ikon cari) ke PNG 390 pt.
// Belum ada desain Stitch untuk lembar ini; memakai token Hudhud yang sama.
//
//   fvm flutter test tool/screenshots/quran_search_screen_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/{cari-ayat-awal,cari-ayat-hasil}.png
// Data dari GET /quran/search?q=sabar&limit=6 di Worker produksi.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_verse_search_sheet.dart';
import 'package:masjid_app/providers/quran_provider.dart';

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
  await family('LPMQ', ['assets/fonts/LPMQ-IsepMisbah.ttf']);
  await family('packages/lucide_icons_flutter/Lucide',
      ['packages/lucide_icons_flutter/assets/lucide.ttf']);
}

Future<void> _shot(WidgetTester tester, String name, String? query) async {
  const size = Size(390, 844);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final fixture = jsonDecode(
          File('tool/screenshots/fixtures/search_sabar.json').readAsStringSync())
      as Map<String, dynamic>;

  await tester.pumpWidget(ProviderScope(
    overrides: [
      surahListProvider('').overrideWith((ref) async => const []),
      quranSearchProvider
          .overrideWith((ref, p) async => QuranSearchPage.fromJson(fixture)),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'NunitoSans', useMaterial3: true),
      home: RepaintBoundary(
        key: const ValueKey('shot'),
        child: Scaffold(
          backgroundColor: const Color(0xFF8A7F7C),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: HudhudPlay.background,
              clipBehavior: Clip.antiAlias,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
              child: QuranVerseSearchSheet(debounce: Duration.zero),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  if (query != null) {
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(const Duration(milliseconds: 10));
    FocusManager.instance.primaryFocus?.unfocus();
  }
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('cari-ayat-awal', (tester) => _shot(tester, 'cari-ayat-awal', null));
  testWidgets('cari-ayat-hasil',
      (tester) => _shot(tester, 'cari-ayat-hasil', 'sabar'));
}
