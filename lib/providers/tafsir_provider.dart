import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/providers/api_providers.dart';

/// Satu sumber tafsir untuk satu ayat (`GET /quran/tafsir/:surah/:ayah`).
class TafsirEntry {
  const TafsirEntry({
    required this.source,
    required this.name,
    required this.kind,
    required this.publisher,
    required this.text,
  });

  final String source;
  final String name;

  /// Jenis tafsir, mis. "Tahlili".
  final String kind;
  final String publisher;
  final String text;

  /// Paragraf tanpa baris kosong.
  List<String> get paragraphs => text
      .split(RegExp(r'\n\s*\n|\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();

  factory TafsirEntry.fromJson(Map<String, dynamic> j) => TafsirEntry(
        source: '${j['source'] ?? ''}',
        name: '${j['name'] ?? 'Tafsir'}',
        kind: '${j['kind'] ?? ''}',
        publisher: '${j['publisher'] ?? ''}',
        text: '${j['text'] ?? ''}',
      );
}

final tafsirProvider = FutureProvider.autoDispose
    .family<List<TafsirEntry>, (int, int)>((ref, key) async {
  final (surah, ayah) = key;
  final res = await ref.read(apiClientProvider).get<Map<String, dynamic>>(
      '/quran/tafsir/$surah/$ayah',
      fromJson: (j) => Map<String, dynamic>.from(j as Map));
  final list = res.data?['tafsir'];
  if (!res.success || list is! List) return const [];
  return [
    for (final t in list)
      if (t is Map) TafsirEntry.fromJson(Map<String, dynamic>.from(t)),
  ];
});
