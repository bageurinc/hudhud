import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/doa_harian_data.dart';
import 'package:masjid_app/models/dzikir_data.dart';
import 'package:masjid_app/pages/tasbih/tasbih_store.dart';
import 'package:masjid_app/providers/api_providers.dart';

/// Konten ibadah yang dulu terpasang di app (Doa Harian, Dzikir pagi/petang, Tasbih) kini
/// dimuat dari backend (D1) dalam bahasa aktif. Respons terakhir yang berhasil disimpan per
/// bahasa, jadi tetap terbaca offline; tanpa cache dan tanpa jaringan, app memakai daftar
/// bawaan (Indonesia) di modelnya.
Future<List<Map<String, dynamic>>?> _loadContent(Ref ref, String path,
    {Map<String, dynamic>? query}) async {
  final key = 'hh_content_${path}_${query?['waktu'] ?? ''}_${AppLanguages.currentCode}';
  try {
    final response = await ref.watch(apiClientProvider).get<List<dynamic>>(
          path,
          queryParameters: query,
          fromJson: (json) => json is List ? json : <dynamic>[],
        );
    final data = response.data ?? const [];
    if (data.isNotEmpty) {
      PreferencesService.setString(key, jsonEncode(data));
      return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
  } catch (_) {
    // jatuh ke cache
  }
  final raw = PreferencesService.getString(key);
  if (raw == null) return null;
  try {
    return (jsonDecode(raw) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  } catch (_) {
    return null;
  }
}

/// `GET /doa/harian`. Halaman yang memakai `DoaHarianData.all` menontonnya agar dibangun ulang.
final doaHarianProvider = FutureProvider<List<DoaHarian>>((ref) async {
  final rows = await _loadContent(ref, '/doa/harian');
  DoaHarianData.setRemote(rows?.map(DoaHarian.fromMap).toList());
  return DoaHarianData.all;
});

/// `GET /doa/dzikir-sesi`.
final dzikirSesiProvider = FutureProvider<List<DzikirItem>>((ref) async {
  final rows = await _loadContent(ref, '/doa/dzikir-sesi');
  DzikirRepository.setRemote(rows?.map(DzikirItem.fromMap).toList());
  return [...DzikirRepository.dzikirPagiList, ...DzikirRepository.dzikirPetangList];
});

/// `GET /doa/tasbih`.
final tasbihFrasaProvider = FutureProvider<List<TasbihPhrase>>((ref) async {
  final rows = await _loadContent(ref, '/doa/tasbih');
  TasbihPhrase.setRemote(rows?.map(TasbihPhrase.fromMap).toList());
  return TasbihPhrase.all;
});
