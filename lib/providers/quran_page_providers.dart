import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/models/quran_models.dart';
import 'package:masjid_app/providers/api_providers.dart';

/// Daftar halaman mushaf dari D1 melalui API, dengan aset JSON sebagai cadangan.
/// Key = path aset: `assets/img/quran/quran-page.json` (Indonesia),
/// `quran-page-madinah.json`, `quran-page-tajwid.json`.
/// Pengganti `HalamanQuranController.getQuran()` (`rootBundle.loadString` +
/// `json.decode`) — bentuk map dipertahankan apa adanya: id, surat, hal, file.
final quranPageListProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, assetPath) async {
  final mode = _modeForAsset(assetPath);
  final client = ref.watch(apiClientProvider);
  try {
    final response = await client.get<List<Map<String, dynamic>>>(
      '${ApiEndpoints.mushaf}/$mode/pages',
      fromJson: (json) => json is List
          ? json.whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[],
    ).timeout(const Duration(seconds: 6));
    final pages = response.data ?? const <Map<String, dynamic>>[];
    // The pager relies on contiguous sequence ids and exactly 620 entries.
    if (response.success &&
        pages.length == 620 &&
        pages
            .asMap()
            .entries
            .every((entry) => entry.value['id'] == entry.key + 1)) {
      return pages;
    }
  } catch (_) {
    // Offline or backend not migrated yet: use the bundled metadata.
  }
  return _localPages(assetPath);
});

final quranPageAyahsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, (String, int)>((ref, key) async {
  final (mode, sequence) = key;
  final client = ref.watch(apiClientProvider);
  try {
    final response = await client.get<List<Map<String, dynamic>>>(
      '${ApiEndpoints.mushaf}/$mode/pages/$sequence/ayahs',
      fromJson: (json) => json is List
          ? json.whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[],
    ).timeout(const Duration(seconds: 6));
    if (response.success) return response.data ?? const [];
  } catch (_) {
    // Keep the 55 bundled coordinates available when offline.
  }
  final pages = await _localPages(_assetForMode(mode));
  if (sequence < 1 || sequence > pages.length) return const [];
  final raw = pages[sequence - 1]['ayahs'];
  return raw is List
      ? raw.whereType<Map<String, dynamic>>().toList()
      : const [];
});

String _modeForAsset(String assetPath) {
  if (assetPath.contains('madinah')) return 'madinah';
  if (assetPath.contains('tajwid')) return 'tajwid';
  return 'indonesia';
}

String _assetForMode(String mode) => switch (mode) {
      'madinah' => 'assets/img/quran/quran-page-madinah.json',
      'tajwid' => 'assets/img/quran/quran-page-tajwid.json',
      _ => 'assets/img/quran/quran-page.json',
    };

Future<List<Map<String, dynamic>>> _localPages(String assetPath) async {
  try {
    final decoded = jsonDecode(await rootBundle.loadString(assetPath));
    return decoded is List
        ? decoded.whereType<Map<String, dynamic>>().toList()
        : const [];
  } catch (_) {
    return const [];
  }
}

/// Hasil pencarian surah untuk modal "Cari".
/// Pengganti `QuranService().getList(search)` → `GET /quran/surah?search=`,
/// yang dulu dipakai controller sebagai `result['data']`.
final quranSurahSearchProvider =
    FutureProvider.family<List<dynamic>, String>((ref, search) async {
  final client = ref.watch(apiClientProvider);
  try {
    final response = await client.get<List<dynamic>>(
      ApiEndpoints.quranSurah,
      queryParameters: {'search': search},
      fromJson: (json) => json is List ? json : const <dynamic>[],
    );
    return response.data ?? const <dynamic>[];
  } catch (_) {
    return const <dynamic>[];
  }
});

/// Data juz dari `GET /quran/juz/{id}` — dipakai "Buka Juz" untuk mencari
/// nomor halaman (`hal`). Pengganti `QuranService().getNumber(numbertogo)`.
final quranJuzPageProvider =
    FutureProvider.family<QuranPageItem?, String>((ref, id) async {
  final client = ref.watch(apiClientProvider);
  try {
    final response = await client.get<QuranPageItem?>(
      '${ApiEndpoints.quranJuz}/$id',
      fromJson: (json) =>
          json is Map<String, dynamic> ? QuranPageItem.fromJson(json) : null,
    );
    return response.data;
  } catch (_) {
    return null;
  }
});
