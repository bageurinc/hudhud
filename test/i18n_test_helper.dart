import 'dart:io';
import 'dart:ui';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Baca semua modul satu bahasa langsung dari `assets/i18n/<kode>/`.
Map<String, dynamic> readI18nFromDisk(String code) {
  final dir = Directory('$i18nRoot/$code');
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return mergeI18nModules({
    for (final f in files)
      i18nModuleName(f.uri.pathSegments.last): f.readAsStringSync(),
  });
}

/// Pasang terjemahan [code] (cadangan: Indonesia) untuk tes widget.
void loadI18nForTest([String code = 'id']) {
  AppLanguages.debugSet(
      AppLanguages.parse(File('$i18nRoot/languages.json').readAsStringSync()));
  AppLanguages.currentCode = code;
  Localization.load(
    Locale(code),
    translations: Translations(readI18nFromDisk(code)),
    fallbackTranslations:
        Translations(readI18nFromDisk(AppLanguages.fallbackCode)),
  );
}
