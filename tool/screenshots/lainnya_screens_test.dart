// ignore_for_file: invalid_use_of_visible_for_testing_member
// Render layar tanpa desain Stitch (Edit Profil, Pengaturan Umum, Artikel)
// ke PNG (390 pt lebar, 2x). Bukan bagian dari suite test biasa.
//
//   fvm flutter test tool/screenshots/lainnya_screens_test.dart --update-goldens
//
// Hasil: tool/screenshots/out/{edit_profil,pengaturan_umum,artikel,
// artikel_detail}.png. Gambar artikel jaringan tampil sebagai gambar cadangan.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shot_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/artikel_data.dart';
import 'package:masjid_app/models/pagination_state.dart';
import 'package:masjid_app/pages/akun/edit/edit_akun_page.dart';
import 'package:masjid_app/pages/artikel/artikel_page.dart';
import 'package:masjid_app/pages/artikel/detail/detail_artikel_page.dart';
import 'package:masjid_app/pages/pengaturan/pengaturan_umum_page.dart';
import 'package:masjid_app/providers/artikel_provider.dart';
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
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons =
      File('${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

List<ArtikelData> _artikel() {
  final raw = (jsonDecode(
          File('tool/screenshots/fixtures/artikel.json').readAsStringSync())
      as Map)['data'] as List;
  return raw.map((e) {
    final m = Map<String, dynamic>.from(e as Map);
    return ArtikelData(
      id: m['id'] as int,
      judul: m['judul'] as String,
      image: '',
      updatedAt: m['updatedAt'] as String? ?? '',
      publishDate: m['publish_date'] as String? ?? '',
      isi: m['isi'] as String?,
      categoryArtikel: {'nama': m['cat_nama'] ?? 'Ibadah'},
    );
  }).toList();
}

class _FakeArtikel extends ArtikelInfiniteNotifier {
  _FakeArtikel(super.ref);

  @override
  Future<void> loadFirstPage() async {
    state = PaginationState<ArtikelData>(items: _artikel(), hasMore: false);
  }
}

Future<void> _shot(WidgetTester tester, String name, Widget page,
    {double height = 844, List<Override> overrides = const []}) async {
  final size = Size(390, height);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'NunitoSans',
          useMaterial3: true,
          brightness: shotBrightness),
      home: RepaintBoundary(key: const ValueKey('shot'), child: page),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'is_login': true,
      'user_data': jsonEncode(
          {'id': 1, 'name': 'Gin Teknologi', 'email': 'gin@contoh.id'}),
      'profile_phone': '081234567890',
      'notif_adzan_enabled': true,
      'notif_adzan_remind': 10,
    });
    await PreferencesService.init();
    await _loadFonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/permissions/methods'),
            (call) async => call.method == 'checkPermissionStatus' ? 1 : null);
  });

  testWidgets('edit_profil', (tester) async {
    await _shot(tester, 'edit_profil', const EditAkunPage());
  });

  testWidgets('pengaturan_umum', (tester) async {
    await _shot(tester, 'pengaturan_umum', const PengaturanUmumPage(),
        height: 1180);
  });

  testWidgets('artikel', (tester) async {
    await _shot(tester, 'artikel', const ArtikelPage(),
        height: 1000,
        overrides: [
          artikelInfiniteProvider.overrideWith((ref) => _FakeArtikel(ref)),
        ]);
  });

  testWidgets('artikel_detail', (tester) async {
    final items = _artikel();
    await _shot(tester, 'artikel_detail', const DetailArtikelPage(id: 126),
        height: 1500,
        overrides: [
          artikelDetailProvider.overrideWith((ref, id) async =>
              ArtikelDetailResult(
                  detail: items.first,
                  lainnya: items.skip(1).take(2).toList(),
                  share: '')),
        ]);
  });
}
