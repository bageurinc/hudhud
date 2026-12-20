// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render layar Mushaf, Tafsir, dan Tersimpan ke PNG (390 pt lebar) untuk
// dibandingkan dengan desain Stitch. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/quran_extra_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/{mushaf,mushaf-madinah,tafsir,tersimpan}.png
// Data ayat & tafsir dari Worker produksi, disimpan di fixtures/ (dipangkas).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/quran/mushaf/mushaf_page.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/pages/quran/tersimpan/tersimpan_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/quran_ayat_providers.dart';
import 'package:masjid_app/providers/tafsir_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/pages/quran/pengaturan/alquran_pengaturan_page.dart';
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
  await family('Amiri', ['assets/fonts/HudhudArabic-Amiri.ttf']);
  await family('LPMQ', ['assets/fonts/LPMQ-IsepMisbah.ttf']);
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons =
      File('${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

final _now = DateTime(2026, 12, 18, 9);

final _mushafImage = MemoryImage(
    File('tool/screenshots/fixtures/mushaf_294.png').readAsBytesSync());

/// Halaman 294 Mushaf Madinah hasil render font KFGQPC (backend/tools/mushaf_madinah).
final _madinahImage = MemoryImage(
    File('tool/screenshots/fixtures/mushaf_madinah_294.png').readAsBytesSync());

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('tool/screenshots/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

Future<void> _shot(WidgetTester tester, String name, Widget page,
    {double height = 1351}) async {
  final size = Size(390, height);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final tafsir = _fixture('tafsir_18_24');
  await tester.pumpWidget(ProviderScope(
    overrides: [
      for (final s in [2, 3, 18, 55, 94])
        surahDetailRawProvider('$s')
            .overrideWith((ref) async => _fixture('surah_$s')),
      tafsirProvider.overrideWith((ref, key) async => [
            for (final t in tafsir['tafsir'] as List)
              TafsirEntry.fromJson(Map<String, dynamic>.from(t as Map)),
          ]),
      dailyProgressProvider
          .overrideWith((ref) => DailyProgressNotifier(clock: () => _now)),
      tilawahProvider.overrideWith((ref) => TilawahNotifier(clock: () => _now)),
      tersimpanClockProvider.overrideWithValue(() => _now),
    ],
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
    final ctx = tester.element(find.byType(Scaffold).first);
    await precacheImage(
        const AssetImage('assets/img/hudhud/mascot_avatar.png'), ctx);
    if (name == 'mushaf') {
      await precacheImage(_mushafImage, ctx);
    }
    if (name == 'mushaf-madinah') {
      await precacheImage(_madinahImage, ctx);
    }
  });
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(() async {
    final today = dayKey(_now);
    SharedPreferences.setMockInitialValues({
      'hh_pages_$today': '292,293,294',
      'hh_ayat_bookmarks': '3:139,94:5,55:13,2:286',
      'hh_ayat_bookmark_meta': jsonEncode({
        '2:286': {'tag': 'favorit', 'note': 'Ayat penguat saat ujian'},
        '55:13': {'tag': 'hafalan'},
        '94:5': {'tag': 'renungan'},
        '3:139': {'tag': 'favorit'},
      }),
      'last_read_namaSurat': 'Al-Kahfi',
      'last_read_surat': '18',
      'last_read_ayat': '24',
      'last_read_at':
          _now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('mushaf', (tester) async {
    // Gambar halaman Mushaf Standar Indonesia 294 dari server gambar produksi.
    mushafImageProvider = (_) => _mushafImage;
    await _shot(
        tester,
        'mushaf',
        MushafPage(
            initialPage: 294,
            images: const {
              294: 'https://nos.wjv-1.neo.id/marbot/quran/indonesia/294.webp'
            },
            edition: MushafEdition.indonesia,
            onEdition: (_) {}),
        height: 1351);
  });

  testWidgets('mushaf-madinah', (tester) async {
    mushafImageProvider = (_) => _madinahImage;
    await _shot(
        tester,
        'mushaf-madinah',
        MushafPage(
            initialPage: 294,
            images: const {
              294:
                  'https://marbot-api.ginteknologi.workers.dev/media/mushaf/madinah/294.webp'
            },
            edition: MushafEdition.madinah,
            onEdition: (_) {}),
        height: 1351);
  });

  testWidgets('tafsir', (tester) async {
    await _shot(tester, 'tafsir', const TafsirPage(surah: 18, ayat: 24),
        height: 1744);
  });

  testWidgets('tersimpan', (tester) async {
    await _shot(tester, 'tersimpan', const TersimpanPage(), height: 1330);
  });

  testWidgets('quran_pengaturan', (tester) async {
    await _shot(tester, 'quran_pengaturan', const AlquranPengaturanPage(),
        height: 1257);
  });
}
