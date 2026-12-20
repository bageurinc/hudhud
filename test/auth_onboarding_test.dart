import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/auth/auth_page.dart';
import 'package:masjid_app/pages/onboarding/onboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, {List<String>? visited}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      GoRoute(
        path: '/auth',
        builder: (_, s) {
          visited?.add(s.uri.toString());
          return const Scaffold(body: Text('AUTH'));
        },
      ),
      GoRoute(path: '/onboard', builder: (_, __) => const SizedBox()),
    ],
  );
  return ProviderScope(child: MaterialApp.router(routerConfig: router));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  testWidgets('onboarding menyimpan target harian lalu ke halaman daftar',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1200) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final visited = <String>[];
    await tester.pumpWidget(_app(const OnboardPage(), visited: visited));

    expect(PreferencesService.dailyTarget, 5);
    await tester.tap(find.text('Serius'));
    await tester.pump();
    await tester.tap(find.text('MULAI SEKARANG'));
    await tester.pumpAndSettle();

    expect(PreferencesService.dailyTarget, 8);
    expect(PreferencesService.onboardingCompleted, isTrue);
    expect(visited.single, '/auth?mode=daftar');
  });

  testWidgets('form daftar memvalidasi nama, email, dan kata sandi',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const AuthPage()));

    // Masuk -> Daftar menampilkan kolom Nama.
    expect(find.text('Nama'), findsNothing);
    await tester.tap(find.text('Daftar'));
    await tester.pump();
    expect(find.text('Nama'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'bukan-email');
    await tester.enterText(find.byType(TextFormField).at(2), 'pendek');
    await tester.tap(find.text('DAFTAR'));
    await tester.pump();

    expect(find.text('Nama wajib diisi'), findsOneWidget);
    expect(find.text('Format email belum benar'), findsOneWidget);
    expect(find.text('Kata sandi minimal 8 karakter'), findsOneWidget);
  });
}
