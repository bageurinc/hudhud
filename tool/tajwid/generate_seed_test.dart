// Pembuat migrasi seed anotasi tajwid dari mesin `Tajwid` (lib/core/quran/tajwid.dart).
// Bukan bagian suite biasa. Dijalankan ulang bila mesin berubah dan seed perlu dibuat ulang
// (baris yang sudah diedit di CMS, sumber = 'manual', tidak ditimpa: INSERT OR IGNORE).
//
//   # teks ayat dari Worker: s1.json ... s114.json di satu folder
//   TAJWID_SURAH_DIR=/tmp/surah TAJWID_OUT=backend/migrations \
//     flutter test tool/tajwid/generate_seed_test.dart
//
// Format `anotasi`: "mulai,akhir,urut;..." (indeks UTF-16, urut = tajwid_hukum.urut).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/quran/tajwid.dart';

void main() {
  test('generate seed', () {
    final dir = Platform.environment['TAJWID_SURAH_DIR']!;
    final out = Platform.environment['TAJWID_OUT'] ?? 'backend/migrations';
    const firstNo = 21;
    const maxBytes = 450 * 1024;
    var file = firstNo;
    var buf = StringBuffer();
    var rows = <String>[];
    var size = 0;
    void flush() {
      if (rows.isEmpty) return;
      final name = '${out}/00${file}_tajwid_ayat_${file - firstNo + 1}.sql';
      // D1 membatasi satu pernyataan (100 KB), jadi dibagi per 100 baris.
      final sb = StringBuffer(
          '-- Seed anotasi tajwid (dibuat mesin Dart, tool/tajwid/generate_seed_test.dart).\n'
          '-- INSERT OR IGNORE: baris yang sudah diedit di CMS tidak ditimpa.\n');
      for (var i = 0; i < rows.length; i += 100) {
        sb.write(
            'INSERT OR IGNORE INTO tajwid_ayat (surah_id, nomor_ayat, panjang, anotasi, sumber, diverifikasi) VALUES\n'
            '${rows.skip(i).take(100).join(",\n")};\n');
      }
      File(name).writeAsStringSync(sb.toString());
      file++;
      rows = [];
      size = 0;
    }

    for (var s = 1; s <= 114; s++) {
      final d = jsonDecode(File('$dir/s$s.json').readAsStringSync())['data']
          ['list'] as List;
      for (final a in d) {
        final t = a['arab'] as String;
        final spans = Tajwid.analyze(t)
            .map((x) => '${x.start},${x.end},${x.rule.index + 1}')
            .join(';');
        final row = "($s, ${a['ayat']}, ${t.length}, '$spans', 'mesin', 0)";
        rows.add(row);
        size += row.length + 2;
        if (size > maxBytes) flush();
      }
    }
    flush();
    buf.write('ok');
  });
}
