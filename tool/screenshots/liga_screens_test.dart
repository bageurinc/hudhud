// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render layar Liga, Lencana, dan Tantangan ke PNG (390 pt lebar, 2x) untuk
// dibandingkan dengan desain Stitch. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/liga_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/{liga,lencana,tantangan}.png
// Papan peringkat memakai data contoh (hanya untuk screenshot).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/gamification/league_models.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/liga/lencana_page.dart';
import 'package:masjid_app/pages/liga/liga_page.dart';
import 'package:masjid_app/pages/liga/tantangan_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/gamification_provider.dart';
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

// Kamis, 17 Des 2026 19:50 WIB (12:50 UTC, zona waktu mesin tes):
// Liga berakhir dalam 3 hari 4 jam.
final _now = DateTime(2026, 12, 17, 12, 50);

final _league = LeagueInfo(
  week: '2026-12-14',
  endsAt: DateTime.utc(2026, 12, 20, 17),
  tier: 2,
  promoteCount: 7,
  demoteCount: 0,
  rank: 4,
  weeklyXp: 860,
  standings: [
    for (final (i, (name, xp)) in const [
      ('Aisyah R.', 1240),
      ('Zaid N.', 1105),
      ('Fatimah A.', 980),
      ('Gin', 860),
      ('Umar F.', 720),
      ('Hasan', 655),
      ('Maryam', 610),
      ('Bilal K.', 580),
      ('Zahra M.', 540),
    ].indexed)
      LeagueStanding(
          userId: i + 1,
          name: name,
          photo: '',
          xp: xp,
          rank: i + 1,
          isMe: name == 'Gin'),
  ],
);

Future<void> _shot(WidgetTester tester, String name, Widget page,
    {double height = 1640, Widget? bottomNav}) async {
  final size = Size(390, height);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      gamificationClockProvider.overrideWithValue(() => _now),
      dailyProgressProvider
          .overrideWith((ref) => DailyProgressNotifier(clock: () => _now)),
      tilawahProvider.overrideWith((ref) => TilawahNotifier(clock: () => _now)),
      leagueProvider.overrideWith((ref) async => _league),
      challengeParticipantsProvider.overrideWith((ref, id) async =>
          const ChallengeParticipants(128,
              ['Aisyah R.', 'Zaid N.', 'Fatimah A.', 'Umar F.', 'Maryam'])),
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
      'assets/img/hudhud/night.png',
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
    String day(int back) => dayKey(_now.subtract(Duration(days: back)));
    SharedPreferences.setMockInitialValues({
      'is_login': true,
      'user_data': jsonEncode({'id': 1, 'name': 'Gin', 'email': 'g@x.id'}),
      'hh_total_xp': 860,
      'hh_streak_count': 13,
      'hh_streak_day': day(0),
      'hh_khatam_done': 1,
      // 30 hari sholat lengkap, 4x Subuh berjamaah, dzikir pagi+petang
      // 50 hari (100 sesi), hadits 10 hari.
      for (var b = 0; b < 30; b++) 'hh_prayers_${day(b)}': '1,2,3,4,5',
      for (var b = 0; b < 50; b++)
        'hh_missions_${day(b)}': b < 10
            ? 'dzikir_pagi,dzikir_petang,hadits'
            : 'dzikir_pagi,dzikir_petang',
      // Al-Mulk Senin-Rabu pekan ini.
      'hh_acts_${day(3)}': 'mulk,subuh_jamaah',
      'hh_acts_${day(2)}': 'mulk,subuh_jamaah',
      'hh_acts_${day(1)}': 'mulk',
      'hh_acts_${day(5)}': 'subuh_jamaah',
      'hh_acts_${day(6)}': 'subuh_jamaah',
      'hh_challenges_joined_2026-12-14': 'mulk7',
      'hh_badge_at_sholat_tepat': '2026-12-18',
      'hh_surah_max': jsonEncode({
        for (var s = 78; s <= 89; s++) '$s': 999,
      }),
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('liga', (tester) async {
    await _shot(tester, 'liga', const LigaPage(),
        height: 1640,
        bottomNav: HudhudBottomNav(selected: 3, onSelect: (_) {}));
  });

  testWidgets('lencana', (tester) async {
    await _shot(tester, 'lencana', const LencanaPage(), height: 1434);
  });

  testWidgets('tantangan', (tester) async {
    await _shot(tester, 'tantangan', const TantanganPage(), height: 1280);
  });
}
