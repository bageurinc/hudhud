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
}
