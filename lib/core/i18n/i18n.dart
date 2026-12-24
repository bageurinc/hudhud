/// Bahasa aplikasi (i18n) berbasis file JSON.
///
/// Struktur aset:
///
/// ```text
/// assets/i18n/
///   languages.json        daftar bahasa yang tersedia
///   id/                   satu folder per bahasa (kode ISO 639-1)
///     common.json         satu file per modul; nama file = awalan kunci
///     akun.json           -> 'akun.title', 'akun.settings.language', ...
///   en/
///     common.json
///     akun.json
/// ```
///
/// Menambah bahasa: salin folder `id/` ke folder kode bahasa baru, terjemahkan
/// isinya, tambahkan entrinya di `languages.json`, dan daftarkan foldernya di
/// bagian `assets` pada `pubspec.yaml` (Flutter tidak membaca subfolder aset
/// secara rekursif). Menambah modul cukup dengan menambah file JSON baru di
/// setiap folder bahasa.
library;

import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:easy_localization/easy_localization.dart' as ez
    show tr, trExists;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const String i18nRoot = 'assets/i18n';

/// Satu bahasa dari `assets/i18n/languages.json`.
class AppLanguage {
  const AppLanguage({
    required this.code,
    required this.name,
    required this.englishName,
  });

  /// Kode ISO 639-1, sama dengan nama foldernya (`id`, `en`, ...).
  final String code;

  /// Nama bahasa dalam bahasanya sendiri ("Bahasa Indonesia", "English").
  final String name;

  /// Nama bahasa dalam bahasa Inggris, untuk keterangan.
  final String englishName;

  Locale get locale => Locale(code);

  factory AppLanguage.fromJson(Map<String, dynamic> json) => AppLanguage(
        code: json['code'] as String,
        name: json['name'] as String,
        englishName: (json['englishName'] as String?) ?? json['name'] as String,
      );

  @override
  bool operator ==(Object other) => other is AppLanguage && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// Daftar bahasa yang tersedia, dibaca sekali saat app dibuka.
class AppLanguages {
  AppLanguages._();

  /// Bahasa cadangan: dipakai bila kunci belum diterjemahkan di bahasa lain.
  static const String fallbackCode = 'id';

  static List<AppLanguage> _all = const [
    AppLanguage(
        code: 'id', name: 'Bahasa Indonesia', englishName: 'Indonesian'),
  ];

  static List<AppLanguage> get all => _all;

  /// Kode bahasa yang terjemahannya sedang dipakai. Diisi oleh `MyApp`
  /// (dari `context.locale`) dan oleh helper tes.
  static String currentCode = fallbackCode;

  static List<Locale> get locales => [for (final l in _all) l.locale];

  static Locale get fallbackLocale => const Locale(fallbackCode);

  static List<AppLanguage> parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    return [
      for (final e in data['languages'] as List)
        AppLanguage.fromJson(e as Map<String, dynamic>)
    ];
  }

  static Future<void> load([AssetBundle? bundle]) async {
    final raw =
        await (bundle ?? rootBundle).loadString('$i18nRoot/languages.json');
    final parsed = parse(raw);
    if (parsed.isNotEmpty) _all = parsed;
  }

  /// Untuk tes.
  static void debugSet(List<AppLanguage> languages) => _all = languages;

  static AppLanguage byCode(String? code) => _all.firstWhere(
        (l) => l.code == code,
        orElse: () => _all.firstWhere((l) => l.code == fallbackCode,
            orElse: () => _all.first),
      );

  /// Bahasa awal: pilihan user bila ada dan masih tersedia, selain itu
  /// bahasa cadangan.
  static Locale startLocale(String? savedCode, {String? deviceCode}) {
    if (savedCode != null) return byCode(savedCode).locale;
    // Belum pernah memilih: ikuti bahasa perangkat bila tersedia, kalau
    // tidak Inggris, dan Indonesia bila Inggris pun tidak ada.
    if (deviceCode == null) return byCode(null).locale;
    var device = deviceCode.toLowerCase();
    if (device == 'in') device = 'id'; // kode lama Android untuk Indonesia
    bool has(String? c) => _all.any((l) => l.code == c);
    if (has(device)) return byCode(device).locale;
    if (has('en')) return byCode('en').locale;
    return byCode(null).locale;
  }
}

/// Gabungkan isi file modul menjadi satu peta terjemahan.
///
/// [modules] berisi nama modul (nama file tanpa `.json`) -> isi JSON-nya.
/// Kunci `judul` di `akun.json` menjadi `akun.judul`.
Map<String, dynamic> mergeI18nModules(Map<String, String> modules) => {
      for (final e in modules.entries)
        e.key: jsonDecode(e.value) as Map<String, dynamic>,
    };

/// Nama modul dari path aset: `assets/i18n/id/akun.json` -> `akun`.
String i18nModuleName(String assetPath) {
  final file = assetPath.split('/').last;
  return file.substring(0, file.length - '.json'.length);
}

/// Memuat semua file `assets/i18n/<kode>/*.json` milik satu bahasa.
class ModularJsonAssetLoader extends AssetLoader {
  const ModularJsonAssetLoader({this.root = i18nRoot});

  final String root;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    final prefix = '$root/${locale.languageCode}/';
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final files = manifest
        .listAssets()
        .where((a) => a.startsWith(prefix) && a.endsWith('.json'))
        .toList()
      ..sort();
    final modules = <String, String>{};
    for (final f in files) {
      modules[i18nModuleName(f)] = await rootBundle.loadString(f);
    }
    return mergeI18nModules(modules);
  }
}

/// `context.t('akun.title')` — terjemahan dari bahasa aktif.
///
/// Memakai `context` supaya widget ikut dibangun ulang saat bahasa diganti.
/// Argumen bernama ditulis `{nama}` di JSON: `context.t('akun.level',
/// args: {'level': '3'})`.
extension I18nContext on BuildContext {
  String t(String key, {Map<String, String>? args}) {
    Localizations.maybeLocaleOf(this);
    return ez.tr(key, namedArgs: args);
  }

  /// Kode bahasa aktif (`id`, `en`, ...).
  String get languageCode {
    Localizations.maybeLocaleOf(this);
    return AppLanguages.currentCode;
  }
}

/// Terjemahan tanpa `context` (toast, teks bagikan, dsb.).
String t(String key, {Map<String, String>? args}) =>
    ez.tr(key, namedArgs: args);

/// Terjemahan [key] bila ada, selain itu [fallback] apa adanya.
String tOr(String key, String fallback, {Map<String, String>? args}) =>
    ez.trExists(key) ? t(key, args: args) : fallback;

/// Nama sholat sesuai bahasa: `Subuh` -> `Fajr` di bahasa Inggris.
String prayerName(String label) =>
    tOr('common.prayer.${label.toLowerCase()}', label);

/// Bangun ulang seluruh halaman setelah bahasa berganti, termasuk widget yang
/// memakai `t()` tanpa `context`. Dipasang di `MaterialApp.builder`.
class I18nRebuilder extends StatefulWidget {
  const I18nRebuilder({super.key, required this.child});
  final Widget child;

  @override
  State<I18nRebuilder> createState() => _I18nRebuilderState();
}

class _I18nRebuilderState extends State<I18nRebuilder> {
  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.maybeLocaleOf(context);
    if (_locale != null && locale != _locale) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void mark(Element e) {
          e.markNeedsBuild();
          e.visitChildren(mark);
        }

        (context as Element).visitChildren(mark);
      });
    }
    _locale = locale;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sama dengan [t]; nama yang tidak bertabrakan dengan variabel lokal `t`.
String i18n(String key, {Map<String, String>? args}) => t(key, args: args);

/// Nama bulan singkat (1 = Januari) sesuai bahasa aktif.
String monthShort(int month) => t('common.month_short.$month');

/// Nama hari singkat (1 = Senin, 7 = Minggu) sesuai bahasa aktif.
String weekdayShort(int weekday) => t('common.weekday_short.$weekday');

/// Nama hari lengkap (1 = Senin, 7 = Minggu) sesuai bahasa aktif.
String weekdayLong(int weekday) => t('common.weekday_long.$weekday');
