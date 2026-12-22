// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render daftar hadits per bab (Sunan Tirmidzi) ke PNG untuk dibandingkan
// dengan Stitch "Detail Hadits (Sunan At-Tirmidzi) - Hudhud". Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/hadits_list_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/hadits_list.png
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
import 'package:masjid_app/pages/hadits/list/hadits_list_page.dart';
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
    const size = Size(390, 1398);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final en = Platform.environment['HH_LANG'] == 'en';

    final items = en
        ? const [
            HaditsData(noHdt: 1, isiArab: 'عَنِ ابْنِ عُمَرَ عَنِ النَّبِيِّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ قَالَ: لَا تُقْبَلُ صَلَاةٌ بِغَيْرِ طُهُورٍ وَلَا صَدَقَةٌ مِنْ غُلُولٍ', isiIndonesia: 'On the authority of Ibn \'Umar (may Allah be pleased with him): The Messenger of Allah said, “Prayer is not accepted without purification, nor charity from ill-gotten wealth.” (Hasan Sahih)'),
            HaditsData(noHdt: 6, isiArab: 'عَنْ أَنَسِ بْنِ مَالِكٍ قَالَ: كَانَ النَّبِيُّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ إِذَا دَخَلَ الْخَلَاءَ قَالَ: اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ', isiIndonesia: 'On the authority of Anas bin Malik (may Allah be pleased with him): When the Prophet entered the toilet he would say: “O Allah, I seek refuge in You from the male and female devils.” (Sahih Bukhari)'),
          ]
        : const [
            HaditsData(noHdt: 1, isiArab: 'عَنِ ابْنِ عُمَرَ عَنِ النَّبِيِّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ قَالَ: لَا تُقْبَلُ صَلَاةٌ بِغَيْرِ طُهُورٍ وَلَا صَدَقَةٌ مِنْ غُلُولٍ', isiIndonesia: 'Dari Ibnu \'Umar radhiyallahu \'anhuma, Rasulullah SAW bersabda: “Sholat tidak akan diterima tanpa bersuci, dan sedekah tidak akan diterima dari harta pengkhianatan (ghulul).” (Hasan)'),
            HaditsData(noHdt: 6, isiArab: 'عَنْ أَنَسِ بْنِ مَالِكٍ قَالَ: كَانَ النَّبِيُّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ إِذَا دَخَلَ الْخَلَاءَ قَالَ: اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ', isiIndonesia: 'Dari Anas bin Malik radhiyallahu \'anhu, Apabila Nabi SAW hendak memasuki kamar kecil, beliau membaca: “Ya Allah, sesungguhnya aku berlindung kepada-Mu dari godaan setan laki-laki dan setan perempuan.” (HR. Bukhari)'),
            HaditsData(noHdt: 20, isiArab: 'عَنِ الْمُغِيرَةِ بْنِ شُعْبَةَ قَالَ: كُنْتُ مَعَ النَّبِيِّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ فِي سَفَرٍ فَأَتَى النَّبِيُّ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ حَاجَتَهُ فَأَبْعَدَ فِي الْمَذْهَبِ', isiIndonesia: 'Dari Al-Mughirah bin Syu\'bah radhiyallahu \'anhu, Aku pernah bersama Nabi SAW dalam suatu perjalanan, lalu beliau hendak menunaikan hajatnya, maka beliau pergi menjauh dari pandangan. (Hasan)'),
          ];

    final router = GoRouter(
      initialLocation: '/hadits/list/tirmidzi?bab=1',
      routes: [
        GoRoute(
            path: '/hadits/list/:id',
            builder: (_, __) => RepaintBoundary(
                key: const ValueKey('shot'), child: const HaditsListPage())),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        haditsBooksProvider.overrideWith((ref) async => [
              const ImamData(
                  imamId: 4,
                  imamSorting: 4,
                  hadits: 3625,
                  longNama: 'Sunan Tirmidzi',
                  namaTabel: 'tirmidzi',
                  babCount: 50)
            ]),
        haditsBabProvider('tirmidzi').overrideWith((ref) async => [
              HaditsBab(
                  id: 1,
                  nama: en ? 'Purification & Wudu Etiquette' : 'Bersuci & Adab Wudhu',
                  urutan: 1,
                  noAwal: 1,
                  noAkhir: 20)
            ]),
        haditsListProvider.overrideWith((ref, params) async => HaditsPageResult(
              items: items,
              pagination: const HaditsPagination(
                  page: 1, limit: 20, total: 3625, totalPages: 182),
            )),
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
        matchesGoldenFile('out/hadits_list.png'));
  });
}
