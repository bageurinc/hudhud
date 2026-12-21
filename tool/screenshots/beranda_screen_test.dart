// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render Beranda (+ nav bawah) ke PNG (390 pt lebar, 2x) untuk dibandingkan
// dengan desain Stitch "Hudhud - Beranda". Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/beranda_screen_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/beranda.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/pages/dashboard/dashboard_page.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/notifikasi_provider.dart';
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

void main() {
  setUpAll(() async {
    final today = dayKey(DateTime.now());
    SharedPreferences.setMockInitialValues({
      'is_login': true,
      'user_data': jsonEncode({'id': 1, 'name': 'Gin', 'email': 'g@x.id'}),
      'location_name': 'Jakarta',
      'location_lat': -6.2088,
      'location_lng': 106.8456,
      'location_timezone': 'Asia/Jakarta',
      'location_source_device': false,
      'daily_target': 7,
      'hh_total_xp': 340,
      'hh_streak_count': 12,
      'hh_streak_day': today,
      'hh_missions_$today': 'quran,dzikir_pagi,doa_makan',
      'hh_prayers_$today': '1,2',
      'last_read_namaSurat': 'Al-Kahfi',
      'last_read_surat': '18',
      'last_read_ayat': '23',
      'last_read_totalAyat': '110',
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('beranda', (tester) async {
    const size = Size(390, 1880);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final jadwal = JadwalShalatModel(
      imsak: '04:20',
      subuh: '04:30',
      terbit: '05:45',
      dzuhur: '11:55',
      ashar: '15:12',
      maghrib: '17:58',
      isya: '19:10',
    );
    final items = jadwal.toItems();
    final info = NextShalatInfo(
      nextShalat: items[2],
      timeRemaining: const Duration(hours: 1, minutes: 24),
      formattedRemaining: '1 jam 24 menit',
      items: items,
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        jadwalShalatProvider.overrideWith((ref) async => jadwal),
        prayerCountdownProvider.overrideWith((ref) => Stream.value(info)),
        notifikasiListProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            fontFamily: 'NunitoSans',
            useMaterial3: true,
            brightness: shotBrightness),
        home: RepaintBoundary(
          key: const ValueKey('shot'),
          child: Scaffold(
            body: const DashboardPage(),
            bottomNavigationBar: HudhudBottomNav(selected: 0, onSelect: (_) {}),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      await precacheImage(
          const AssetImage('assets/img/hudhud/mascot_avatar.png'),
          tester.element(find.byType(DashboardPage)));
    });
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byKey(const ValueKey('shot')),
        matchesGoldenFile('out/beranda.png'));
  });
}
