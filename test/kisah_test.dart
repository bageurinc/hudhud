import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/core/network/api_client.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/theme/hudhud_theme.dart';
import 'package:masjid_app/models/kisah_model.dart';
import 'package:masjid_app/models/menu_bottom_data.dart';
import 'package:masjid_app/pages/kisah/kisah_detail_page.dart';
import 'package:masjid_app/pages/kisah/kisah_page.dart';
import 'package:masjid_app/providers/home_nav_provider.dart';
import 'package:masjid_app/providers/kisah_provider.dart';

class _FakeKisahRepository extends KisahRepository {
  _FakeKisahRepository() : super(ApiClient(baseUrl: 'http://localhost'));
  bool failOnce = false;
  bool missingDetail = false;
  final categoriesRequested = <String?>[];

  @override
  Future<List<KisahKategori>> categories() async {
    if (failOnce) {
      failOnce = false;
      throw Exception('offline');
    }
    return [
      const KisahKategori(id: 1, slug: 'para-nabi', nama: 'Kisah Para Nabi')
    ];
  }

  @override
  Future<List<KisahModel>> list({String? category, required int page}) async {
    categoriesRequested.add(category);
    if (page > 1) return [];
    return [
      const KisahModel(
        id: 7,
        slug: 'nabi-yusuf',
        judul: 'Nabi Yusuf',
        ringkasan: 'Kisah kesabaran',
        kategoriNama: 'Kisah Para Nabi',
      )
    ];
  }

  @override
  Future<KisahModel> detail(int id) async {
    if (missingDetail) throw NotFoundException();
    return const KisahModel(
      id: 7,
      slug: 'nabi-yusuf',
      judul: 'Nabi Yusuf',
      ringkasan: 'Kisah kesabaran',
      kategoriNama: 'Kisah Para Nabi',
      isi: 'Bacaan singkat.',
      rujukan: 'Al-Quran, Surah Yusuf (12):1–111',
    );
  }
}

void main() {
  test('urutan dan tipe lima tab konsisten', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final menus = container.read(homeBottomMenuListProvider);
    expect(menus.map((item) => item.navType).toList(), [
      BottomBarEnum.beranda,
      BottomBarEnum.alquran,
      BottomBarEnum.ibadah,
      BottomBarEnum.liga,
      BottomBarEnum.account,
    ]);
    for (var index = 0; index < menus.length; index++) {
      container.read(homeBottomNavIndexProvider.notifier).state = index;
      expect(container.read(homeBottomNavTypeProvider), menus[index].navType);
    }
  });

  testWidgets('kategori, coba lagi, detail, dan rujukan terlihat',
      (tester) async {
    final repository = _FakeKisahRepository()..failOnce = true;
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const KisahPage()),
      GoRoute(path: '/kisah/:id', builder: (_, __) => const KisahDetailPage()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [kisahRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp.router(
        theme: ThemeData(extensions: const [HudhudTheme.light]),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Kisah belum dapat dimuat'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Nabi Yusuf'), findsOneWidget);
    await tester.tap(find.text('Kisah Para Nabi').first);
    await tester.pumpAndSettle();
    expect(repository.categoriesRequested, [null, 'para-nabi']);
    await tester.tap(find.text('Nabi Yusuf'));
    await tester.pumpAndSettle();
    expect(find.text('Bacaan singkat.'), findsOneWidget);
    expect(find.text('Al-Quran, Surah Yusuf (12):1–111'), findsOneWidget);
  });

  testWidgets('daftar kisah tetap terbaca pada layar sempit dan teks besar',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final repository = _FakeKisahRepository();
    await tester.pumpWidget(ProviderScope(
      overrides: [kisahRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: ThemeData(extensions: const [HudhudTheme.light]),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const KisahPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Nabi Yusuf'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail hilang menampilkan keadaan tidak ditemukan',
      (tester) async {
    final repository = _FakeKisahRepository()..missingDetail = true;
    final router = GoRouter(initialLocation: '/kisah/7', routes: [
      GoRoute(path: '/kisah/:id', builder: (_, __) => const KisahDetailPage()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [kisahRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp.router(
        theme: ThemeData(extensions: const [HudhudTheme.light]),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Kisah tidak ditemukan'), findsOneWidget);
  });
}
