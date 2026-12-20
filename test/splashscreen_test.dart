import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/pages/splashscreen/splashscreen_page.dart';

void main() {
  testWidgets('splash memakai lencana native di tengah layar', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
      home: SplashscreenPage(startTasks: false),
    ));

    final badge = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName ==
            'assets/img/splash/splash_badge.png');
    expect(badge, findsOneWidget);
    // Frame pertama: posisi & ukuran sama dengan splash native.
    expect(t.getRect(badge), Rect.fromCenter(
        center: const Offset(195, 422), width: 160, height: 160));

    await t.pump(SplashscreenPage.duration);
    expect(find.text('Hudhud'), findsOneWidget);
    expect(find.text('Teman ibadah, setiap hari'), findsOneWidget);
  });
}
