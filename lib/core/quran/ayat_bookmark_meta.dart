import 'dart:convert';

import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Label ayat tersimpan (Stitch "Tersimpan").
enum AyatTag {
  favorit('Favorit'),
  hafalan('Hafalan'),
  renungan('Renungan');

  const AyatTag(this._label);
  final String _label;
  String get label => tOr('quran.tag.$name', _label);

  static AyatTag? parse(Object? v) =>
      AyatTag.values.where((t) => t.name == v).firstOrNull;
}

class AyatBookmarkMeta {
  const AyatBookmarkMeta({this.tag, this.note = ''});

  final AyatTag? tag;
  final String note;

  bool get isEmpty => tag == null && note.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        if (tag != null) 'tag': tag!.name,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      };
}

/// Label dan catatan per ayat tersimpan (`surah:ayat`). Daftar ayatnya
/// sendiri tetap di `TilawahState.bookmarks`.
class AyatBookmarkMetaStore {
  AyatBookmarkMetaStore._();

  static const _key = 'hh_ayat_bookmark_meta';

  static Map<String, AyatBookmarkMeta> all() {
    try {
      final raw = jsonDecode(PreferencesService.getString(_key) ?? '{}');
      if (raw is! Map) return {};
      return {
        for (final e in raw.entries)
          if (e.value is Map)
            '${e.key}': AyatBookmarkMeta(
              tag: AyatTag.parse((e.value as Map)['tag']),
              note: '${(e.value as Map)['note'] ?? ''}',
            ),
      };
    } catch (_) {
      return {};
    }
  }

  static AyatBookmarkMeta of(String key) =>
      all()[key] ?? const AyatBookmarkMeta();

  static void put(String key, AyatBookmarkMeta meta) {
    final map = all();
    if (meta.isEmpty) {
      map.remove(key);
    } else {
      map[key] = meta;
    }
    PreferencesService.setString(_key,
        jsonEncode({for (final e in map.entries) e.key: e.value.toJson()}));
  }
}
