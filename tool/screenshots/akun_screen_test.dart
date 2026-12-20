// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render tab Akun ke PNG (390 pt lebar, 2x) untuk dibandingkan dengan desain
// Stitch. Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/akun_screen_test.dart
//
// Hasil: tool/screenshots/out/akun.png
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/akun/akun_page.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/providers/akun_provider.dart';
import 'package:masjid_app/providers/akun_stats_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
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

// Jumat, 18 Des 2026.
final _now = DateTime(2026, 12, 18, 13, 48);

void main() {
  setUpAll(() async {
    String day(int back) => dayKey(_now.subtract(Duration(days: back)));
    // Senin (4 hari lalu) … Jumat (hari ini).
    SharedPreferences.setMockInitialValues({
      'is_login': true,
      'user_data':
          jsonEncode({'id': 1, 'name': 'Gin', 'email': 'gin@hudhud.app'}),
      'location_name': 'Jakarta',
      'daily_target': 5,
      'hh_theme_mode': HudhudPlay.dark ? 'dark' : 'light',
      'hh_total_xp': 8640,
      'hh_streak_count': 12,
      'hh_streak_day': day(0),
      'hh_joined_at': '2026-12-01',
      'hh_khatam_done': 1,
      // Sen 60, Sel 80, Rab 40, Kam 65, Jum 100
      'hh_prayers_${day(4)}': '1,2,3,4,5', 'hh_missions_${day(4)}': 'hadits',
      'hh_prayers_${day(3)}': '1,2,3,4,5', 'hh_missions_${day(3)}': 'quran',
      'hh_tilawah_reward_${day(3)}': true, 'hh_reward_tasbih_${day(3)}': true,
      'hh_prayers_${day(2)}': '1,2,3,4',
      'hh_prayers_${day(1)}': '1,2,3,4,5', 'hh_missions_${day(1)}': 'hadits',
      'hh_reward_doa_makan_${day(1)}': true,
      'hh_prayers_${day(0)}': '1,2,3,4,5',
      'hh_missions_${day(0)}': 'quran,dzikir_pagi,hadits,dzikir_petang',
      'hh_prayers_${day(5)}': '1,2,3,4,5',
      'hh_prayers_${day(6)}': '1,2,3,4',
    });
    await PreferencesService.init();
    await _loadFonts();
  });

  testWidgets('akun', (tester) async {
    const size = Size(390, 1674);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        akunClockProvider.overrideWithValue(() => _now),
        appVersionProvider.overrideWith((ref) async => '2.0.0'),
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
          child: Scaffold(
            body: const AkunPage(),
            bottomNavigationBar: HudhudBottomNav(selected: 4, onSelect: (_) {}),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Simpan 2x langsung dari RepaintBoundary agar setajam desain Stitch.
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('tool/screenshots/out/akun.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
