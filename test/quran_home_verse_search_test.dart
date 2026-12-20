import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/storage/quran_reading_progress_storage.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_verse_search_sheet.dart';
import 'package:masjid_app/providers/quran_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <QuranSearchParams>[];

  QuranSearchPage fakeSearch(QuranSearchParams p) {
    calls.add(p);
    if (p.query == 'zzz') return QuranSearchPage.empty;
    if (p.surah == 1) {
      return const QuranSearchPage(
        hits: [
          QuranSearchHit(
              surat: 1,
              namaSurat: 'Al-Fatihah',
              ayat: 5,
              juz: 1,
              arab: 'اِيَّاكَ نَعْبُدُ',
              terjemahan: 'Hanya kepada Engkaulah kami menyembah'),
        ],
        page: 1,
        total: 1,
        totalPages: 1,
      );
    }
    // 25 hasil dalam dua halaman.
    final start = (p.page - 1) * 20;
    final n = p.page == 1 ? 20 : 5;
    return QuranSearchPage(
      hits: [
        for (var i = 0; i < n; i++)
          QuranSearchHit(
              surat: 2,
              namaSurat: 'Al-Baqarah',
              ayat: start + i + 1,
              juz: 1,
              arab: 'الم',
              terjemahan: 'Bersabarlah ${start + i + 1}'),
      ],
      page: p.page,
      total: 25,
      totalPages: 2,
    );
  }

  Future<void> pumpPage(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    QuranReadingProgressStorage.save(const QuranReadingProgress(
      mode: QuranReadingMode.ayat,
      surahName: 'Al-Baqarah',
      surahNumber: 2,
      ayatNumber: 5,
    ));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        surahListProvider('').overrideWith((ref) async => [
              SurahModel(id: 1, nama: 'Al-Fatihah', jumlahAyat: 7),
              SurahModel(id: 2, nama: 'Al-Baqarah', jumlahAyat: 286),
            ]),
        surahDetailProvider(1).overrideWith((ref) async => [
              AyatModel(
                  surat: 1,
                  ayat: 2,
                  arab: 'اَلْحَمْدُ لِلّٰهِ رَبِّ الْعٰلَمِيْنَۙ',
                  arti: 'Segala puji bagi Allah'),
              AyatModel(surat: 1, ayat: 3, arab: 'الرَّحْمٰنِ', arti: 'Pengasih'),
            ]),
        quranSearchProvider.overrideWith((ref, p) async => fakeSearch(p)),
      ],
      child: MaterialApp.router(
        theme: ThemeData(extensions: const [HudhudTheme.light]),
        routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, __) => const AlquranPage()),
          GoRoute(
            path: '/quran/baca/:id',
            builder: (_, s) => Text(
                'baca ${s.pathParameters['id']}:${s.uri.queryParameters['ayat']}'),
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cari ayat'));
    await tester.pumpAndSettle();
  }

  testWidgets('cari ayat di seluruh Al-Qur\'an lewat server, bertahap',
      (tester) async {
    calls.clear();
    await pumpPage(tester);
    expect(find.text('Cari di seluruh Al-Qur\'an'), findsOneWidget);
    expect(find.text('Semua surah'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sa');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Ketik minimal 3 huruf.'), findsOneWidget);
    expect(calls, isEmpty);

    await tester.enterText(find.byType(TextField), 'sabar');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('25 ayat ditemukan'), findsOneWidget);
    expect(calls.single, const QuranSearchParams('sabar'));
    expect(find.text('Al-Baqarah · Ayat 1'), findsOneWidget);

    // Gulir ke bawah memuat halaman 2.
    await tester.dragUntilVisible(find.text('Al-Baqarah · Ayat 25'),
        find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(calls.last, const QuranSearchParams('sabar', page: 2));
    expect(calls.where((c) => c.page == 2), hasLength(1));

    // Bacaan terakhir tidak berubah karena mencari.
    expect(QuranReadingProgressStorage.getLatest()?.ayatNumber, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saring ke satu surah, kosong, dan teks Arab', (tester) async {
    calls.clear();
    await pumpPage(tester);

    await tester.tap(find.text('Semua surah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al-Fatihah').last);
    await tester.pumpAndSettle();
    expect(find.text('Al-Fatihah'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'menyembah');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(calls.last, const QuranSearchParams('menyembah', surah: 1));
    expect(find.text('1 ayat ditemukan'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Ayat tidak ditemukan'), findsOneWidget);
    expect(find.text('Coba kata lain di Al-Fatihah.'), findsOneWidget);

    // Huruf Arab tanpa harakat tetap cocok, dicari di surah pilihan.
    await tester.enterText(find.byType(TextField), 'الحمد');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('1 ayat ditemukan'), findsOneWidget);
    await tester.tap(find.text('Al-Fatihah · Ayat 2'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranVerseSearchSheet), findsNothing);
    expect(find.text('baca 1:2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teks Arab tanpa surah meminta pilih surah', (tester) async {
    await pumpPage(tester);
    await tester.enterText(find.byType(TextField), 'الحمد');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Pilih surah untuk teks Arab'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranVerseSearchSheet), findsNothing);
  });

  test('arabicSearchKey mengabaikan harakat dan menyamakan alif', () {
    expect(arabicSearchKey('اَلْحَمْدُ لِلّٰهِ'), 'الحمد لله');
    expect(arabicSearchKey('إِنَّ'), 'ان');
  });

  test('QuranSearchPage membaca meta dari jawaban API', () {
    final p = QuranSearchPage.fromJson({
      'success': true,
      'data': [
        {'surat': 2, 'nama_surat': 'Al-Baqarah', 'ayat': 255, 'juz': 3}
      ],
      'page': 1,
      'total': 21,
      'totalPages': 2,
    });
    expect(p.hits.single.namaSurat, 'Al-Baqarah');
    expect(p.hasMore, isTrue);
  });
}
