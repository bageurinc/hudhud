import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/providers/quran_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tab Al-Qur\'an: target, terakhir dibaca, daftar, dan tab',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'last_read_namaSurat': 'Al-Kahf',
      'last_read_surat': '18',
      'last_read_ayat': '24',
    });
    await PreferencesService.init();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        surahListProvider('').overrideWith((ref) async => List.generate(
              30,
              (index) => SurahModel(
                id: index + 1,
                nama: 'Surah ${index + 1}',
                tipe: 'mekah',
                jumlahAyat: 7,
              ),
            )),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [HudhudTheme.light]),
        home: const Scaffold(body: AlquranPage()),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('"Tinggal 5 halaman lagi!"'), findsOneWidget);
    expect(find.text('0/5 halaman hari ini'), findsOneWidget);
    expect(find.text('Surah Al-Kahf'), findsOneWidget);
    expect(find.text('ayat 24 • Juz 15'), findsOneWidget);
    expect(find.text('Surah 1'), findsOneWidget);
    expect(find.text('Makkiyah • 7 ayat'), findsWidgets);

    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1'), findsOneWidget);

    await tester.ensureVisible(find.text('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada ayat yang ditandai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
