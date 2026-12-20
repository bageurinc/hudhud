// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render layar tab Ibadah ke PNG (390 pt lebar, 2x) untuk dibandingkan dengan
// desain Stitch. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/ibadah_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/{ibadah,kiblat,dzikir_petang,tasbih,doa_harian,
// masjid_terdekat,pengaturan_adzan}.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/models/nearby_masjid_model.dart';
import 'package:masjid_app/pages/doa/doa_harian_page.dart';
import 'package:masjid_app/pages/dzikir/dzikir_sesi_page.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/ibadah/ibadah_page.dart';
import 'package:masjid_app/pages/kiblat/kiblat_page.dart';
import 'package:masjid_app/pages/masjid_terdekat/cari_masjid_page.dart';
import 'package:masjid_app/pages/pengaturan/pengaturan_adzan_page.dart';
import 'package:masjid_app/pages/tasbih/tasbih_page.dart';
import 'package:masjid_app/pages/tasbih/tasbih_store.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/home_nav_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/nearby_masjid_provider.dart';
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

// Jumat, 18 Des 2026 13:48 WIB — 1j 24m sebelum Ashar.
final _now = DateTime(2026, 12, 18, 13, 48);

final _jadwal = JadwalShalatModel(
  imsak: '04:12',
  subuh: '04:22',
  terbit: '05:40',
  dzuhur: '11:52',
  ashar: '15:12',
  maghrib: '18:05',
  isya: '19:18',
);

final _masjids = [
  const NearbyMasjid(
      id: '1',
      name: 'Masjid Istiqlal',
      latitude: -6.2050,
      longitude: 106.8462,
      distanceInMeters: 450,
      address: 'Jl. Taman Wijaya Kusuma, Pasar Baru'),
  const NearbyMasjid(
      id: '2',
      name: 'Masjid Cut Meutia',
      latitude: -6.2060,
      longitude: 106.8380,
      distanceInMeters: 650),
  const NearbyMasjid(
      id: '3',
      name: 'Masjid Sunda Kelapa',
      latitude: -6.2040,
      longitude: 106.8500,
      distanceInMeters: 820),
  const NearbyMasjid(
      id: '4',
      name: 'Mushola Al-Ikhlas',
      latitude: -6.2110,
      longitude: 106.8410,
      distanceInMeters: 900),
];

Future<void> _shot(
  WidgetTester tester,
  String name,
  Widget page, {
  double height = 1880,
  Widget? bottomNav,
}) async {
  final size = Size(390, height);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final info = NextShalatInfo(
    nextShalat: _jadwal.toItems()[2],
    timeRemaining: const Duration(hours: 1, minutes: 24),
    formattedRemaining: '1 jam 24 menit',
    items: _jadwal.toItems(),
  );

  await tester.pumpWidget(ProviderScope(
    overrides: [
      jadwalShalatProvider.overrideWith((ref) async => _jadwal),
      prayerCountdownProvider.overrideWith((ref) => Stream.value(info)),
      nearbyMasjidsProvider.overrideWith((ref) async => _masjids),
      homeBottomNavIndexProvider.overrideWith((ref) => 2),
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
        child: Scaffold(body: page, bottomNavigationBar: bottomNav),
      ),
    ),
  ));
  await tester.runAsync(() async {
    final ctx = tester.element(find.byType(Scaffold).first);
    for (final a in [
      'assets/img/hudhud/mascot_avatar.png',
      'assets/img/masjid.png',
    ]) {
      await precacheImage(AssetImage(a), ctx);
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
    String day(int back) => dayKey(_now.subtract(Duration(days: back)));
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
      'hh_missions_$today': 'dzikir_pagi',
      'hh_prayers_$today': '1,2',
      for (var b = 1; b <= 5; b++) 'hh_prayers_${day(b)}': '1,2,3,4,5',
      'notif_adzan_enabled': true,
      'notif_adzan_imsak': false,
      'notif_adzan_remind': 10,
      'notif_adzan_sound_ashar': 'bunyi',
      'notif_adzan_sound_isya': 'bunyi',
      'notif_extra_tilawah': false,
      'hh_doa_hafalan': jsonEncode({'bangun_tidur': 3, 'masuk_masjid': 2}),
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('ibadah', (tester) async {
    await _shot(tester, 'ibadah', IbadahPage(clock: () => _now),
        height: 2000,
        bottomNav: HudhudBottomNav(selected: 2, onSelect: (_) {}));
  });

  testWidgets('kiblat', (tester) async {
    await _shot(tester, 'kiblat', const KiblatPage(debugHeading: 293),
        height: 942);
  });

  testWidgets('dzikir_petang', (tester) async {
    const idx = 9; // Tasbih 100 kali petang
    await _shot(
        tester,
        'dzikir_petang',
        DzikirSesiPage(
            waktu: 'petang', initialIndex: idx, initialCounts: const {110: 37}),
        height: 884);
  });

  testWidgets('tasbih', (tester) async {
    await _shot(
        tester,
        'tasbih',
        const TasbihPage(
            initial: TasbihSnapshot(count: 27, rounds: 2, target: 100)),
        height: 884);
  });

  testWidgets('doa_harian', (tester) async {
    await _shot(
        tester, 'doa_harian', DoaHarianPage(today: DateTime(2026, 12, 18)),
        height: 1700);
  });

  testWidgets('masjid_terdekat', (tester) async {
    await _shot(
        tester, 'masjid_terdekat', const CariMasjidPage(showTiles: false),
        height: 1064);
  });

  testWidgets('pengaturan_adzan', (tester) async {
    await _shot(tester, 'pengaturan_adzan',
        const PengaturanAdzanPage(audioEnabled: false),
        height: 2000);
  });
}
