import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/user_model.dart';
import 'package:masjid_app/pages/akun/akun_page.dart';
import 'package:masjid_app/pages/akun/edit/edit_akun_page.dart';
import 'package:masjid_app/pages/pengaturan/pengaturan_umum_page.dart';
import 'package:masjid_app/providers/akun_provider.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _masuk(int id, String name) async {
  SharedPreferences.setMockInitialValues({
    'is_login': true,
    'onboarding_completed': true,
    'user_data': jsonEncode({'id': id, 'name': name, 'email': 'a@b.id'}),
    'profile_phone_1': '0812',
  });
  await PreferencesService.init();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pilihan target harian dapat digulir di layar pendek',
      (tester) async {
    await _masuk(1, 'Siti');
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [appVersionProvider.overrideWith((ref) async => '1')],
      child: const MaterialApp(home: Scaffold(body: AkunPage())),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Target Harian'), 300);
    await tester.tap(find.text('Target Harian'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Intens'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Intens'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('simpan profil menutup Edit Profil tanpa mengulang app',
      (tester) async {
    await _masuk(1, 'Siti');
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final router = c.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: MaterialApp.router(routerConfig: router)));
    router.go(AppRoutes.pengaturanUmum);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 5)); // timer splash
    router.push(AppRoutes.profileEdit);
    await tester.pumpAndSettle();
    expect(find.byType(EditAkunPage), findsOneWidget);

    // Seperti AkunRepository.simpanProfile lalu context.pop().
    PreferencesService.userJson =
        jsonEncode({'id': 1, 'name': 'Siti Aminah', 'email': 'a@b.id'});
    c.read(authNotifierProvider.notifier).checkAuthStatus();
    await Future<void>.value();
    router.pop();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(c.read(routerProvider), same(router));
    expect(find.byType(EditAkunPage), findsNothing);
    expect(find.byType(PengaturanUmumPage), findsOneWidget);
    router.push(AppRoutes.profileEdit);
    await tester.pumpAndSettle();
    expect(find.text('Siti Aminah'), findsOneWidget);
  });

  for (final (id, name, tamu) in [
    (0, 'Tamu (Guest)', true),
    (1, 'Siti', false)
  ]) {
    testWidgets('tab Akun untuk ${tamu ? 'tamu' : 'akun'}', (tester) async {
      await _masuk(id, name);
      tester.view.physicalSize = const Size(360, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [appVersionProvider.overrideWith((ref) async => '1')],
        child: const MaterialApp(home: Scaffold(body: AkunPage())),
      ));
      await tester.pump();
      expect(find.text('Edit Profil'), tamu ? findsNothing : findsOneWidget);
      expect(find.text('Keluar'), tamu ? findsNothing : findsOneWidget);
      expect(
          find.text('Masuk ke Hudhud'), tamu ? findsOneWidget : findsNothing);
      expect(find.text(tamu ? 'Tamu' : 'Siti'), findsOneWidget);
    });
  }

  test('inisial mengabaikan tanda baca, nomor HP terpisah per akun', () async {
    await _masuk(1, 'Siti');
    expect(UserModel.initialsOf('Siti (Aminah)'), 'SA');
    expect(UserModel.initialsOf(''), 'H');
    expect(AkunRepository.savedPhone(1), '0812');
    expect(AkunRepository.savedPhone(2), '');
  });
}
