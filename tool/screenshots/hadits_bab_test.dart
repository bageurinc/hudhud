// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render daftar hadits per bab (Sunan Tirmidzi) ke PNG untuk dibandingkan
// dengan Stitch "Detail Hadits (Sunan At-Tirmidzi) - Hudhud". Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/hadits_bab_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/hadits_bab.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/hadist_data.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/pages/hadits/bab/hadits_bab_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/hadits_providers.dart';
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
  await family('Amiri', ['assets/fonts/HudhudArabic-Amiri.ttf']);
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons =
      File('${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}


final _now = DateTime(2026, 12, 18, 13, 48);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'hadits_saved_v2': jsonEncode([
        {
          'namaTabel': 'tirmidzi',
          'longNama': 'Sunan Tirmidzi',
          'noHdt': 6,
          'savedAt': 1,
          'snippet': 'x'
        }
      ]),
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('hadits list', (tester) async {
    const size = Size(390, 884);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final en = Platform.environment['HH_LANG'] == 'en';

    final router = GoRouter(
      initialLocation: '/hadits/bab/bukhari',
      routes: [
        GoRoute(
            path: '/hadits/bab/:id',
            builder: (_, __) => RepaintBoundary(
                key: const ValueKey('shot'), child: const HaditsBabPage())),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        haditsBooksProvider.overrideWith((ref) async => [
              const ImamData(
                  imamId: 1,
                  imamSorting: 1,
                  hadits: 6638,
                  longNama: 'Shahih Bukhari',
                  namaTabel: 'bukhari',
                  babCount: 97)
            ]),
        haditsBabProvider('bukhari').overrideWith((ref) async => [
              for (final (i, e) in [
                (en ? 'Beginning of Revelation' : 'Permulaan Wahyu', 1, 6),
                (en ? 'Faith' : 'Iman', 7, 56),
                (en ? 'Knowledge' : 'Ilmu', 57, 131),
                (en ? 'Wudu (Purification)' : 'Wudhu (Bersuci)', 132, 239),
                (en ? 'Bathing (Ghusl)' : 'Mandi (Ghusl)', 240, 284),
                (en ? 'Menstruation' : 'Haid', 285, 321),
                (en ? 'Tayammum' : 'Tayamum', 322, 348),
              ].indexed)
                HaditsBab(
                    id: i + 1,
                    nama: e.$1,
                    urutan: i + 1,
                    noAwal: e.$2,
                    noAkhir: e.$3)
            ]),
        dailyProgressProvider
            .overrideWith((ref) => DailyProgressNotifier(clock: () => _now)),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: ThemeData(
            fontFamily: 'NunitoSans',
            useMaterial3: true,
            brightness: shotBrightness,
            extensions: [
              HudhudPlay.dark ? HudhudTheme.dark : HudhudTheme.light
            ]),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byKey(const ValueKey('shot')),
        matchesGoldenFile('out/hadits_bab.png'));
  });
}
