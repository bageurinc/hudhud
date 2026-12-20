// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render tab Al-Qur'an, Baca Surah, dan Tilawah Selesai ke PNG (390 pt,
// 2x) untuk dibandingkan dengan desain Stitch. Bukan bagian suite biasa.
//
//   fvm flutter test tool/screenshots/quran_screens_test.dart --update-goldens
//
// Data ayat diambil dari Worker produksi lalu disimpan di fixtures/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/baca/tilawah_selesai_page.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/quran_ayat_providers.dart';
import 'package:masjid_app/providers/quran_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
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
  await family('Amiri',
      ['assets/fonts/hh_amiri_400.ttf', 'assets/fonts/hh_amiri_700.ttf']);
  await family('Roboto', ['assets/fonts/Roboto-Regular.ttf']);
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

Map<String, Object> _prefs() {
  final now = DateTime.now();
  final today = dayKey(now);
  final days = [
    for (var i = 0; i < 7; i++) dayKey(now.subtract(Duration(days: i + 1)))
  ];
  return {
    'is_login': true,
    'hh_total_xp': 340,
    'hh_streak_count': 12,
    'hh_streak_day': today,
    'hh_pages_$today': '293,294,295',
    'hh_khatam_done': 1,
    'hh_khatam_pages': [for (var p = 1; p <= 230; p++) p].join(','),
    'hh_surah_max': jsonEncode({
      '1': 7,
      '2': 34,
      '18': 44,
      for (var s = 78; s <= 114; s++) '$s': 999,
    }),
    'hh_tilawah_days': days.join(','),
    'last_read_namaSurat': 'Al-Kahf',
    'last_read_surat': '18',
    'last_read_ayat': '24',
    'last_read_totalAyat': '110',
  };
}

Future<void> _shoot(WidgetTester tester, String name, Size size, Widget page,
    {List<Override> overrides = const []}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'NunitoSans',
          useMaterial3: true,
          brightness: shotBrightness,
          extensions: const [HudhudTheme.light]),
      home: RepaintBoundary(key: const ValueKey('shot'), child: page),
    ),
  ));
  await tester.runAsync(() async {
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el);
    }
  });
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  late List<Map<String, dynamic>> surahs;
  late Map<String, dynamic> kahf;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(_prefs());
    await PreferencesService.init();
    await _loadFonts();
    surahs = (jsonDecode(File('tool/screenshots/fixtures/surah_list.json')
            .readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    kahf = jsonDecode(
            File('tool/screenshots/fixtures/surah_18.json').readAsStringSync())
        as Map<String, dynamic>;
  });

  testWidgets('alquran', (tester) async {
    // Sama dengan desain: surah 1-5 dan 18.
    final shown = [
      for (final s in surahs)
        if ([1, 2, 3, 4, 5, 18].contains(s['id'])) SurahModel.fromJson(s)
    ];
    await _shoot(
      tester,
      'alquran',
      const Size(390, 1554),
      Scaffold(
        body: const AlquranPage(),
        bottomNavigationBar: HudhudBottomNav(selected: 1, onSelect: (_) {}),
      ),
      overrides: [surahListProvider('').overrideWith((ref) async => shown)],
    );
  });

  testWidgets('baca_surah', (tester) async {
    await _shoot(
      tester,
      'baca_surah',
      const Size(390, 2122),
      const BacaSurahPage(surah: 18, initialAyat: 24, previewPlayingAyat: 24),
      overrides: [
        surahDetailRawProvider('18').overrideWith((ref) async => kahf),
      ],
    );
  });

  testWidgets('tilawah_selesai', (tester) async {
    await _shoot(
      tester,
      'tilawah_selesai',
      const Size(390, 928),
      const TilawahSelesaiPage(
          args: TilawahSelesaiArgs(pages: 5, newBadges: {QuranBadge.tilawah7})),
    );
  });
}
