import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/kiblat/kiblat_compass.dart';
import 'package:masjid_app/pages/kiblat/kiblat_math.dart';
import 'package:masjid_app/pages/kiblat/kiblat_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Sudut pembanding diambil dari arah kiblat yang sudah dipublikasikan.
  test('arah kiblat sesuai acuan', () {
    expect(qiblaBearing(-6.2, 106.816), closeTo(295.2, 0.3)); // Jakarta
    expect(qiblaBearing(51.5074, -0.1278), closeTo(119.0, 0.3)); // London
    expect(qiblaBearing(40.7128, -74.006), closeTo(58.5, 0.3)); // New York
  });

  test('arah kiblat kota Indonesia dan lainnya', () {
    expect(qiblaBearing(-5.1477, 119.4327), closeTo(292.5, 0.3)); // Makassar
    expect(qiblaBearing(-7.2575, 112.7521), closeTo(294.0, 0.3)); // Surabaya
    expect(qiblaBearing(-2.5337, 140.7181), closeTo(291.3, 0.3)); // Jayapura
    expect(qiblaBearing(3.5952, 98.6722), closeTo(292.8, 0.3)); // Medan
    expect(qiblaBearing(-33.8688, 151.2093), closeTo(277.5, 0.3)); // Sydney
  });

  test('heading: koreksi deklinasi dan nilai tidak sah', () {
    expect(trueHeadingFrom(350, declination: 15), closeTo(5, 0.001));
    expect(trueHeadingFrom(10, declination: -15), closeTo(355, 0.001));
    expect(trueHeadingFrom(90), 90);
    expect(trueHeadingFrom(-1), isNull);
    expect(trueHeadingFrom(-65, allowNegative: true), closeTo(295, 0.001));
    expect(trueHeadingFrom(-180, allowNegative: true), closeTo(180, 0.001));
    expect(trueHeadingFrom(-65, declination: 1.5, allowNegative: true),
        closeTo(296.5, 0.001));
    expect(trueHeadingFrom(double.nan), isNull);
    expect(trueHeadingFrom(double.nan, allowNegative: true), isNull);
  });

  test('selalu dalam rentang 0..360', () {
    for (final lat in [-90.0, -45.0, 0.0, 21.4, 45.0, 89.0]) {
      for (final lng in [-180.0, -90.0, 0.0, 39.8, 106.8, 180.0]) {
        final bearing = qiblaBearing(lat, lng);
        expect(bearing, greaterThanOrEqualTo(0), reason: '$lat,$lng');
        expect(bearing, lessThan(360), reason: '$lat,$lng');
      }
    }
  });

  test('jarak ke Ka\'bah', () {
    expect(distanceToKaaba(-6.2, 106.816), closeTo(7917, 15)); // Jakarta
    expect(distanceToKaaba(51.5074, -0.1278), closeTo(4794, 15)); // London
    expect(kKaabaLatitude, closeTo(21.4225, 0.001));
  });

  test('selisih sudut ambil jalur terpendek', () {
    expect(shortestAngleDelta(359, 1), closeTo(2, 0.001));
    expect(shortestAngleDelta(1, 359), closeTo(-2, 0.001));
    expect(shortestAngleDelta(10, 350), closeTo(-20, 0.001));
    expect(shortestAngleDelta(100, 100), closeTo(0, 0.001));
    expect(shortestAngleDelta(0, 180).abs(), closeTo(180, 0.001));
  });

  testWidgets('KiblatCompass: Ka\'bah di ujung dan reset saat heading null',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.square(
              dimension: 256,
              child: KiblatCompass(qiblaBearing: 295, heading: 135),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Maskot ada di tengah (128, 128), sedangkan Ka'bah harus di dekat tepi,
    // tidak bertumpuk dengan maskot.
    final center = tester.getCenter(find.byType(KiblatCompass));
    final kaabaCenter = tester.getCenter(find.byType(ClipRRect).first);
    expect((kaabaCenter - center).distance, greaterThan(80));

    // Saat heading kembali null (kalibrasi), kompas kembali ke utara (0°).
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.square(
              dimension: 256,
              child: KiblatCompass(qiblaBearing: 0, heading: null),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final kaabaAtNorth = tester.getCenter(find.byType(ClipRRect).first);
    expect(kaabaAtNorth.dx, closeTo(center.dx, 2));
    expect(kaabaAtNorth.dy, lessThan(center.dy - 80));
  });

  testWidgets('KiblatPage: status pill tidak overflow di layar sempit (360px)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: KiblatPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect(tester.takeException(), isNull);
  });
}
