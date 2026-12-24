import 'dart:ui' show Color;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/quran/tajwid.dart';

/// Hukum yang jatuh pada `needle` pertama di [text].
Set<TajwidRule> rulesAt(String text, String needle) {
  final i = text.indexOf(needle);
  expect(i, greaterThanOrEqualTo(0), reason: 'teks tidak memuat $needle');
  final e = i + needle.length;
  return {
    for (final s in Tajwid.analyze(text))
      if (s.start < e && s.end > i) s.rule,
  };
}

void main() {
  test('teks tidak pernah diubah, hanya dipotong per hukum', () {
    const t = 'مِنْ رَّبِّهِمْ ۙ وَاُولٰۤىِٕكَ';
    final joined = Tajwid.spans(t, dark: false)
        .map((s) => (s as dynamic).text as String)
        .join();
    expect(joined, t);
  });

  test('idgham bilaghunnah: nun mati + ra bertasydid di kata berikutnya', () {
    const t = 'اُولٰۤىِٕكَ عَلٰى هُدًى مِّنْ رَّبِّهِمْ ۙ';
    expect(rulesAt(t, 'نْ'), {TajwidRule.idghamBilaGhunnah});
    expect(rulesAt(t, 'رَّ'), {TajwidRule.idghamBilaGhunnah});
  });

  test('idgham bighunnah dan tanwin', () {
    const t = 'مَنْ يَّقُوْلُ';
    expect(rulesAt(t, 'نْ'), {TajwidRule.idghamGhunnah});
    expect(rulesAt(t, 'يَّ'), {TajwidRule.idghamGhunnah});
    const w = 'غِشَاوَةٌ وَّلَهُمْ';
    expect(rulesAt(w, 'ةٌ'), {TajwidRule.idghamGhunnah});
  });

  test('ikhfa dan iqlab', () {
    expect(rulesAt('مِنْ شَرِّ', 'نْ'), {TajwidRule.ikhfa});
    expect(rulesAt('مِنْۢ بَعْدِ', 'نْۢ'), {TajwidRule.iqlab});
    expect(rulesAt('سَمِيْعٌۢ بَصِيْرٌ', 'عٌۢ'), {TajwidRule.iqlab});
    expect(rulesAt('قَاۤىِٕمًاۢ بِالْقِسْطِ', 'مًا'), {TajwidRule.iqlab});
  });

  test('nun mati sebelum huruf izhar tidak diwarnai', () {
    expect(rulesAt('مَنْ آمَنَ', 'نْ'), isEmpty);
  });

  test('mim sukun sebelum ba = syafawi', () {
    expect(rulesAt('هُمْ بِمُؤْمِنِيْنَ', 'مْ'), {TajwidRule.syafawi});
  });

  test('ghunnah pada nun dan mim bertasydid', () {
    expect(rulesAt('اِنَّ الَّذِيْنَ', 'نَّ'), {TajwidRule.ghunnah});
  });

  test('qalqalah: sukun di tengah kata dan huruf terakhir ayat', () {
    expect(rulesAt('اَبْصَارِهِمْ', 'بْ'), {TajwidRule.qalqalah});
    expect(rulesAt('اللّٰهُ الصَّمَدُۚ', 'دُۚ'), {TajwidRule.qalqalah});
  });

  test('mad: asli, wajib (munfasil), lazim, dan arid di akhir ayat', () {
    expect(rulesAt('ذٰلِكَ', 'ذٰ'), {TajwidRule.maddAsli});
    expect(rulesAt('بِمَا\u0653 اُنْزِلَ', 'ا\u0653'), {TajwidRule.maddWajib});
    expect(rulesAt('الضَّا\u06E4لِّيْنَ', 'ا\u06E4'), {TajwidRule.maddLazim});
    expect(rulesAt('الرَّحِيْمِ', 'يْ'), {TajwidRule.maddArid});
  });

  test('alif pembawa harakat bukan huruf mad', () {
    expect(rulesAt('وَاِيَّاكَ', 'اِ'), isEmpty);
  });

  test('lam syamsiyah', () {
    expect(rulesAt('الصَّمَدُ', 'ل'), {TajwidRule.lamSyamsiyah});
    expect(rulesAt('الْحَمْدُ', 'لْ'), isEmpty);
  });

  group('data dari server (CMS)', () {
    tearDown(Tajwid.resetConfig);
    const t = 'قُلْ هُوَ اللّٰهُ اَحَدٌۚ';

    String joined(List<InlineSpan> l) =>
        l.map((s) => (s as TextSpan).text).join();
    Color? colorOf(List<InlineSpan> l, int i) => (l[i] as TextSpan).style?.color;

    test('TajwidAyat.parse: format benar, rusak membatalkan ayat', () {
      final a = TajwidAyat.parse(10, '0,3,7;4,6,1')!;
      expect(a.spans.map((s) => '${s.start},${s.end},${s.rule.key}'),
          ['0,3,qalqalah', '4,6,ghunnah']);
      expect(TajwidAyat.parse(10, ''), isNotNull);
      for (final bad in ['0,3', '5,3,1', '0,99,1', '4,6,1;0,3,7', 'a,b,c']) {
        expect(TajwidAyat.parse(10, bad), isNull, reason: bad);
      }
      expect(TajwidAyat.parse(10, '0,3,99')!.spans, isEmpty); // hukum tak dikenal dilewati
    });

    test('anotasi server dipakai bila panjang sama, mesin lokal bila beda', () {
      final remote = TajwidAyat.parse(t.length, '0,2,1')!;
      final withRemote = Tajwid.spans(t, dark: false, remote: remote);
      expect(joined(withRemote), t);
      expect(colorOf(withRemote, 0), TajwidRule.ghunnah.color(false));
      expect(withRemote.length, 2); // [0,2) berwarna + sisanya polos

      final stale = TajwidAyat.parse(t.length + 1, '0,2,1')!;
      final local = Tajwid.spans(t, dark: false, remote: stale);
      expect(local.length, Tajwid.spans(t, dark: false).length);
    });

    test('warna dan hukum nonaktif dari server', () {
      Tajwid.configure([
        const TajwidHukum(
            kode: 'qalqalah',
            urut: 7,
            light: Color(0xFF112233),
            dark: Color(0xFF445566),
            judul: 'Pantulan',
            deskripsi: 'x'),
      ]);
      expect(TajwidRule.qalqalah.color(false), const Color(0xFF112233));
      expect(TajwidRule.qalqalah.color(true), const Color(0xFF445566));
      expect(TajwidRule.qalqalah.title, 'Pantulan');
      expect(Tajwid.visibleRules, [TajwidRule.qalqalah]);
      // hukum lain nonaktif: tidak diwarnai
      final l = Tajwid.spans('مِنْ شَرِّ', dark: false);
      expect(l.length, 1);
    });
  });
}
