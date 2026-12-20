import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/pages/hadits/hadits_hari_ini.dart';

void main() {
  test('arbainNoForDay bergilir 1..42 menurut hari dalam tahun', () {
    expect(arbainNoForDay(DateTime(2026, 1, 1)), 1);
    expect(arbainNoForDay(DateTime(2026, 2, 11)), 42); // hari ke-42
    expect(arbainNoForDay(DateTime(2026, 2, 12)), 1);
    expect(arbainNoForDay(DateTime(2026, 12, 18, 23, 59)), 16);
  });

  test('haditsQuote mengambil sabda setelah "bersabda", bukan pertanyaan', () {
    const indo = 'Dari Abu Hurairah bahwa seorang laki-laki berkata kepada '
        'Nabi: “Berilah aku nasihat.” Beliau mengulanginya beberapa kali, '
        'beliau bersabda: ”Janganlah engkau marah, wahai saudaraku.” '
        '(HR. Al Bukhari).';
    expect(haditsQuote(indo), 'Janganlah engkau marah, wahai saudaraku.');
  });

  test('haditsQuote memakai kutipan terpanjang bila tak ada "bersabda"', () {
    const indo = 'Ia berkata: “Pendek saja ya.” lalu “Ini kutipan yang jauh '
        'lebih panjang dari yang pertama.”';
    expect(haditsQuote(indo),
        'Ini kutipan yang jauh lebih panjang dari yang pertama.');
    expect(
        haditsQuote('Ia bertanya: ”Berilah aku nasihat.” Beliau bersabda: '
            '”Janganlah engkau marah.” (HR. Al Bukhari).'),
        'Janganlah engkau marah.');
    expect(haditsQuote('Tanpa kutipan sama sekali.'),
        'Tanpa kutipan sama sekali.');
  });

  test('haditsGrade hanya memberi label bila keterangannya jelas', () {
    expect(haditsGrade('… (HR. Al Bukhari dan Muslim)'), 'Shahih');
    expect(haditsGrade('… (HR. At Tirmidzi, hadits hasan shahih)'), 'Hasan');
    expect(haditsGrade('… lihat kritikan tentang lemahnya hadits ini'), isNull);
    expect(haditsGrade('… dan sebagiannya oleh Al Bukhari'), isNull);
    expect(haditsGrade('… (HR. Ahmad)'), isNull);
  });

  test('formatRibuan memakai titik', () {
    expect(formatRibuan(42), '42');
    expect(formatRibuan(7008), '7.008');
    expect(formatRibuan(1234567), '1.234.567');
  });

  test('haditsQuote dan haditsGrade bekerja untuk teks Inggris', () {
    const en = 'On the authority of Abu Hurayrah: A man said to the Prophet, '
        '“Counsel me,” so he said, “Do not become angry.” [Al-Bukhari]';
    expect(haditsQuote(en), 'Do not become angry.');
    expect(haditsGrade(en), 'Shahih');
  });
}
