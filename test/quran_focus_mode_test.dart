import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Fokus sembunyikan navbar + toast, tap 1x munculkan, tap 2x putar layar',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();

    final orientations = <List<String>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        orientations.add(List<String>.from(call.arguments as List));
      }
      return null;
    });

    final sample = SurahReading(
      id: 2,
      name: 'Al-Baqarah',
      arabic: 'البقرة',
      tipe: 'madaniyah',
      verses: [
        AyatModel(
          surat: 2,
          ayat: 1,
          arab: 'الم',
          latin: 'Alif lam mim',
          arti: 'Alif Lam Mim.',
          audioUrl: '',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahReadingProvider(2).overrideWith((_) async => sample),
        ],
        child: const MaterialApp(home: BacaSurahPage(surah: 2)),
      ),
    );
    await tester.pumpAndSettle();

    // Awalnya header & tombol Fokus tampil.
    expect(find.text('Fokus'), findsOneWidget);

    // Ketuk Fokus -> header hilang & toast muncul.
    await tester.tap(find.text('Fokus'));
    await tester.pump();
    expect(find.text('Fokus'), findsNothing);
    expect(
      find.text(
        'Mode fokus aktif • Ketuk 1x tampilkan menu, 2x layar mendatar',
      ),
      findsOneWidget,
    );

    // Ketuk 1x di area baca -> header muncul kembali.
    await tester.tap(find.text('الم'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Fokus'), findsOneWidget);

    // Ketuk 2x di area baca -> orientasi berganti ke landscape.
    await tester.tap(find.text('الم'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('الم'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      orientations.last,
      contains('DeviceOrientation.landscapeLeft'),
    );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
}
