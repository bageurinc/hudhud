import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/core/quiz/quiz.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/api_providers.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Soal kuis hari ini dalam bahasa aktif. Respons yang berhasil disimpan per
/// tanggal + bahasa, jadi kuis tetap bisa dikerjakan offline setelah dibuka sekali.
final kuisHarianProvider = FutureProvider<List<QuizQuestion>>((ref) async {
  final day = dayKey(DateTime.now());
  final key = 'hh_kuis_soal_${day}_${AppLanguages.currentCode}';
  List<QuizQuestion> parse(List<dynamic> rows) => rows
      .whereType<Map>()
      .map((e) => QuizQuestion.fromMap(Map<String, dynamic>.from(e)))
      .where((q) => q.valid)
      .toList();

  final cached = PreferencesService.getString(key);
  if (cached != null) {
    try {
      final list = parse(jsonDecode(cached) as List);
      if (list.isNotEmpty) return list;
    } catch (_) {}
  }
  try {
    final response = await ref.watch(apiClientProvider).get<List<dynamic>>(
          ApiEndpoints.kuisHarian,
          queryParameters: {'date': day},
          fromJson: (json) => json is List ? json : <dynamic>[],
        );
    final rows = response.data ?? const [];
    final list = parse(rows);
    if (list.isNotEmpty) PreferencesService.setString(key, jsonEncode(rows));
    return list;
  } catch (_) {
    return const [];
  }
});
