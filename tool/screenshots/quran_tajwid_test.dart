// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render teks Al-Qur'an berwarna tajwid, legenda, dan Preferensi ke PNG.
// Bukan bagian suite biasa; tema gelap: HH_THEME=dark.
//
//   fvm flutter test tool/screenshots/quran_tajwid_test.dart --update-goldens
//
// Data ayat diambil dari Worker produksi lalu disimpan di fixtures/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/component/tajwid_legend.dart';
import 'package:masjid_app/pages/quran/pengaturan/alquran_pengaturan_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/quran_ayat_providers.dart';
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
    'quran_show_tajwid': true,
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
  late Map<String, dynamic> baqarah;
  final suffix = HudhudPlay.dark ? 'dark' : 'light';

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(_prefs());
    await PreferencesService.init();
    await _loadFonts();
    baqarah = jsonDecode(
            File('tool/screenshots/fixtures/surah_2_tajwid.json').readAsStringSync())
        as Map<String, dynamic>;
  });

  testWidgets('baca_tajwid', (tester) async {
    await _shoot(
      tester,
      'tajwid_baca_$suffix',
      const Size(390, 1500),
      const BacaSurahPage(surah: 2, initialAyat: 2),
      overrides: [
        surahDetailRawProvider('2').overrideWith((ref) async => baqarah),
      ],
    );
  });

  testWidgets('legenda_tajwid', (tester) async {
    await _shoot(
      tester,
      'tajwid_legenda_$suffix',
      const Size(390, 900),
      Scaffold(
          backgroundColor: HudhudPlay.background,
          body: const Align(
              alignment: Alignment.bottomCenter, child: TajwidLegendSheet())),
    );
  });

  testWidgets('pengaturan_tajwid', (tester) async {
    await _shoot(
      tester,
      'tajwid_pengaturan_$suffix',
      const Size(390, 1100),
      const AlquranPengaturanPage(),
    );
  });
}
