import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart' as ez;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/language_sheet.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';

import 'i18n_test_helper.dart';

/// Semua kunci daun dari peta bersarang, mis. `akun.settings.language`.
Set<String> _keys(Map<String, dynamic> map, [String prefix = '']) => {
      for (final e in map.entries)
        if (e.value is Map<String, dynamic>)
          ..._keys(e.value as Map<String, dynamic>, '$prefix${e.key}.')
        else
          '$prefix${e.key}',
    };

void main() {
  final languages =
      AppLanguages.parse(File('$i18nRoot/languages.json').readAsStringSync());

  tearDown(() => loadI18nForTest('id'));

  test('languages.json memuat Indonesia dan Inggris', () {
    expect(languages.map((l) => l.code), containsAll(['id', 'en']));
    expect(languages.map((l) => l.code), contains(AppLanguages.fallbackCode));
  });

  test('setiap bahasa punya folder dan terdaftar di pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final l in languages) {
      expect(Directory('$i18nRoot/${l.code}').existsSync(), isTrue,
          reason: 'folder $i18nRoot/${l.code}/ belum ada');
      expect(pubspec, contains('- $i18nRoot/${l.code}/'),
          reason: '$i18nRoot/${l.code}/ belum didaftarkan di pubspec.yaml');
    }
  });

  test('setiap file JSON valid', () {
    for (final f in Directory(i18nRoot)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      expect(() => jsonDecode(f.readAsStringSync()), returnsNormally,
          reason: f.path);
    }
  });

  test('semua bahasa punya modul dan kunci yang sama dengan Indonesia', () {
    final base = _keys(readI18nFromDisk(AppLanguages.fallbackCode));
    for (final l in languages) {
      final keys = _keys(readI18nFromDisk(l.code));
      expect(base.difference(keys), isEmpty,
          reason: 'kunci yang belum diterjemahkan di ${l.code}');
      expect(keys.difference(base), isEmpty,
          reason: 'kunci di ${l.code} yang tidak ada di id');
    }
  });

  test('nama modul diambil dari nama file', () {
    expect(i18nModuleName('assets/i18n/en/akun.json'), 'akun');
    final merged = mergeI18nModules({'akun': '{"title": "Account"}'});
    expect((merged['akun'] as Map)['title'], 'Account');
  });

  test('bahasa awal: pilihan tersimpan, lalu cadangan', () {
    AppLanguages.debugSet(languages);
    expect(AppLanguages.startLocale('en'), const Locale('en'));
    expect(AppLanguages.startLocale(null), const Locale('id'));
    expect(AppLanguages.startLocale('xx'), const Locale('id'));
    // Belum memilih: ikuti perangkat, selain itu Inggris.
    expect(AppLanguages.startLocale(null, deviceCode: 'id'), const Locale('id'));
    expect(AppLanguages.startLocale(null, deviceCode: 'in'), const Locale('id'));
    expect(AppLanguages.startLocale(null, deviceCode: 'en'), const Locale('en'));
    expect(AppLanguages.startLocale(null, deviceCode: 'fr'), const Locale('en'));
    // Pilihan sendiri tidak berubah oleh bahasa perangkat.
    expect(AppLanguages.startLocale('id', deviceCode: 'en'), const Locale('id'));
  });

  test('tr membaca bahasa aktif dan argumen bernama', () {
    loadI18nForTest('en');
    expect(t('nav.home'), 'Home');
    expect(t('akun.level', args: {'level': '3'}), 'Level 3');
    loadI18nForTest('id');
    expect(t('nav.home'), 'Beranda');
    expect(ez.tr('common.days', namedArgs: {'count': '7'}), '7 hari');
  });

  testWidgets('navigasi bawah ikut bahasa aktif', (tester) async {
    Widget app(Locale locale) => MaterialApp(
          locale: locale,
          home: Scaffold(
              bottomNavigationBar:
                  HudhudBottomNav(selected: 0, onSelect: (_) {})),
        );
    await tester.pumpWidget(app(const Locale('id')));
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Ibadah'), findsOneWidget);

    loadI18nForTest('en');
    await tester.pumpWidget(app(const Locale('en')));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Worship'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
  });

  testWidgets('lembar bahasa menampilkan semua bahasa', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showLanguageSheet(context),
          child: const Text('buka'),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    expect(find.text('Bahasa'), findsOneWidget);
    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('lembar bahasa memakai latar gelap saat dark mode',
      (tester) async {
    HudhudPlay.dark = true;
    addTearDown(() => HudhudPlay.dark = false);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showLanguageSheet(context),
          child: const Text('buka'),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    final cards = tester.widgetList<TactileCard>(find.byType(TactileCard));
    final unselected = cards.firstWhere((c) => c.semanticLabel == 'English');
    expect(unselected.color, HudhudPlay.surface);
    expect(unselected.color!.computeLuminance(), lessThan(0.1));
  });
}
