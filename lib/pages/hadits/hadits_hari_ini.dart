/// Logika murni kartu "Hadits Hari Ini" dan grid kitab di halaman Hadits.
///
/// Hadits hari ini diambil bergilir dari Arba'in An-Nawawiyah (42 hadits),
/// satu per hari, sehingga semua pengguna membaca hadits yang sama.
library;

import 'package:masjid_app/core/i18n/i18n.dart';

const int kArbainTotal = 42;
const String kArbainTable = 'arbain';

/// Nomor hadits Arba'in untuk [day] (1..42), bergilir menurut hari ke-N
/// dalam tahun.
int arbainNoForDay(DateTime day) {
  final start = DateTime(day.year, 1, 1);
  final dayOfYear =
      DateTime(day.year, day.month, day.day).difference(start).inDays;
  return dayOfYear % kArbainTotal + 1;
}

/// Kutipan sabda dari terjemahan, untuk kartu ringkas:
/// 1. kutipan pertama setelah kata "bersabda" (sabda Nabi, bukan pertanyaan
///    penanya), bila cukup panjang dan bukan pengantar ("Katakanlah:");
/// 2. kalau tidak ada, kutipan “…” terpanjang;
/// 3. kalau tidak ada juga, seluruh terjemahan.
String haditsQuote(String indo) {
  final text = indo.replaceAll(RegExp(r'\s+'), ' ').trim();
  bool isQ(String c) => c == '“' || c == '”' || c == '"';
  bool usable(String q, int min) => q.length >= min && !q.endsWith(':');

  final i = text.indexOf('bersabda');
  if (i >= 0) {
    var j = i;
    while (j < text.length && !isQ(text[j])) {
      j++;
    }
    var k = j + 1;
    while (k < text.length && !isQ(text[k])) {
      k++;
    }
    if (k < text.length) {
      final q = text.substring(j + 1, k).trim();
      if (usable(q, 10)) return q;
    }
  }

  String? best;
  for (final m in RegExp(r'“([^“”]+)”').allMatches(text)) {
    final q = m.group(1)!.trim();
    if (usable(q, 20) && (best == null || q.length > best.length)) best = q;
  }
  return best ?? text;
}

/// Derajat hadits menurut keterangan di terjemahannya. `null` bila tidak
/// jelas: lebih baik tanpa label daripada label yang keliru.
String? haditsGrade(String indo) {
  final t = indo.toLowerCase();
  if (t.contains('weak') ||
      t.contains('lemah') ||
      t.contains('dha’if') ||
      t.contains("dha'if") ||
      t.contains('dhaif') ||
      t.contains('sebagian')) {
    return null;
  }
  if (t.contains('hasan')) return 'Hasan';
  if (t.contains('bukhari') || t.contains('muslim')) return 'Shahih';
  return null;
}

/// 7008 → "7.008".
String formatRibuan(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Nama tampil kitab (ejaan Stitch). Kunci = `namaTabel` dari API.
const Map<String, String> kKitabNama = {
  'bukhari': 'Shahih Bukhari',
  'muslim': 'Shahih Muslim',
  'abudaud': 'Sunan Abu Dawud',
  'tirmidzi': 'Sunan Tirmidzi',
  'nasai': "Sunan Nasa'i",
  'ibnumajah': 'Sunan Ibnu Majah',
  'arbain': 'Arbain Nawawi',
  'ahmad': 'Musnad Ahmad',
  'malik': "Muwaththa' Malik",
  'darimi': 'Sunan Ad-Darimi',
};

/// Enam kitab utama (Kutubus Sittah) di grid, urut seperti Stitch.
const List<String> kKutubusSittah = [
  'bukhari',
  'muslim',
  'abudaud',
  'tirmidzi',
  'nasai',
  'ibnumajah',
];

String kitabNama(String namaTabel, String fallback) {
  final nama = kKitabNama[namaTabel];
  return nama == null ? fallback : tOr('hadits.kitab_name.$namaTabel', nama);
}
