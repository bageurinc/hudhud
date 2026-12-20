// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render halaman Hadits ke PNG (390 pt lebar, 2x) untuk dibandingkan dengan
// desain Stitch "Hudhud - Hadits". Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/hadits_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/hadits.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/hadist_data.dart';
import 'package:masjid_app/pages/hadits/hadits_page.dart';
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

final _now = DateTime(2026, 12, 18, 13, 48); // Arbain no. 16

List<dynamic> _fixture(String name) =>
    (jsonDecode(File('tool/screenshots/fixtures/$name').readAsStringSync())
        as Map)['data'] as List;

void main() {
  setUpAll(() async {
    final saved = [
      for (var i = 1; i <= 12; i++)
        {
          'namaTabel': 'arbain',
          'longNama': "Hadits Arba'in An-Nawawiyah",
          'noHdt': i,
          'savedAt': 1000 + i,
          'snippet': i == 12
              ? (Platform.environment['HH_LANG'] == 'en'
                  ? 'Part of the perfection of someone’s Islam is his leaving that which does not concern him'
                  : 'Di antara kebaikan Islam seseorang adalah meninggalkan perkara yang tidak bermanfaat baginya')
              : null,
        },
      for (var i = 1; i <= 300; i += 3)
        {
          'namaTabel': 'bukhari',
          'longNama': 'Shahih Bukhari',
          'noHdt': i,
          'savedAt': i
        },
      for (var i = 1; i <= 40; i += 4)
        {
          'namaTabel': 'muslim',
          'longNama': 'Shahih Muslim',
          'noHdt': i,
          'savedAt': i
        },
    ];
    SharedPreferences.setMockInitialValues({
      'hadits_saved_v2': jsonEncode(saved),
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('hadits', (tester) async {
    const size = Size(390, 1640);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final books = _fixture('hadits_kitab.json')
        .map((e) => ImamData.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final hadits = _fixture(Platform.environment['HH_LANG'] == 'en'
            ? 'hadits_arbain_16_en.json'
            : 'hadits_arbain_16.json')
        .map((e) => HaditsData.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        haditsBooksProvider.overrideWith((ref) async => books),
        haditsTemaProvider.overrideWith((ref) async => const [
              HaditsTema(id: 4, nama: 'Fikih', jumlah: 1018),
              HaditsTema(id: 5, nama: 'Adab', jumlah: 654),
              HaditsTema(id: 3, nama: 'Akidah', jumlah: 379),
              HaditsTema(id: 7, nama: 'Sejarah', jumlah: 192),
              HaditsTema(id: 6, nama: 'Dakwah', jumlah: 87),
              HaditsTema(id: 1, nama: 'Al-Qur`an', jumlah: 49),
            ]),
        haditsListProvider.overrideWith((ref, params) async => HaditsPageResult(
              items: hadits,
              pagination: const HaditsPagination(
                  page: 1, limit: 1, total: 1, totalPages: 1),
            )),
        dailyProgressProvider
            .overrideWith((ref) => DailyProgressNotifier(clock: () => _now)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            fontFamily: 'NunitoSans',
            useMaterial3: true,
            brightness: shotBrightness),
        home: RepaintBoundary(
          key: const ValueKey('shot'),
          child: HaditsPage(today: _now),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byKey(const ValueKey('shot')),
        matchesGoldenFile('out/hadits.png'));
  });
}
