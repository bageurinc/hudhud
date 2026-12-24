import 'dart:ui' show Color;

import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Hukum tajwid yang diwarnai pada teks ayat.
enum TajwidRule {
  ghunnah,
  ikhfa,
  idghamGhunnah,
  idghamBilaGhunnah,
  iqlab,
  syafawi,
  qalqalah,
  maddAsli,
  maddWajib,
  maddLazim,
  maddArid,
  lamSyamsiyah;

  /// Warna di tema terang / gelap. Dipilih agar tiap hukum mudah dibedakan
  /// dan tetap terbaca di atas latar kartu kedua tema.
  Color color(bool dark) {
    final h = Tajwid._hukum[this];
    if (h != null) return dark ? h.dark : h.light;
    return dark ? _dark[index] : _light[index];
  }

  String get key => switch (this) {
        ghunnah => 'ghunnah',
        ikhfa => 'ikhfa',
        idghamGhunnah => 'idgham_ghunnah',
        idghamBilaGhunnah => 'idgham_bila',
        iqlab => 'iqlab',
        syafawi => 'syafawi',
        qalqalah => 'qalqalah',
        maddAsli => 'madd_asli',
        maddWajib => 'madd_wajib',
        maddLazim => 'madd_lazim',
        maddArid => 'madd_arid',
        lamSyamsiyah => 'lam_syamsiyah',
      };

  String get title => Tajwid._hukum[this]?.judul ?? i18n('quran.tajwid_$key');
  String get desc =>
      Tajwid._hukum[this]?.deskripsi ?? i18n('quran.tajwid_${key}_desc');

  static const _light = <Color>[
    Color(0xFF1E8E3E), // ghunnah
    Color(0xFFD97706), // ikhfa
    Color(0xFF0E7490), // idgham bi ghunnah
    Color(0xFF64748B), // idgham bila ghunnah
    Color(0xFF7C3AED), // iqlab
    Color(0xFFDB2777), // syafawi
    Color(0xFF2563EB), // qalqalah
    Color(0xFFE2542B), // madd asli
    Color(0xFFC81E1E), // madd wajib/jaiz
    Color(0xFF8A0F0F), // madd lazim
    Color(0xFFB45309), // madd 'arid
    Color(0xFF94A3B8), // lam syamsiyah
  ];

  static const _dark = <Color>[
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFF22D3EE),
    Color(0xFF94A3B8),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFF60A5FA),
    Color(0xFFFB923C),
    Color(0xFFF87171),
    Color(0xFFFCA5A5),
    Color(0xFFFCD34D),
    Color(0xFF64748B),
  ];
}

/// Potongan teks (indeks UTF-16) yang terkena satu hukum tajwid.
class TajwidSpan {
  const TajwidSpan(this.start, this.end, this.rule);
  final int start;
  final int end;
  final TajwidRule rule;

  @override
  String toString() => '$rule[$start,$end)';
}

/// Satu hukum dari server (`GET /quran/tajwid/hukum`): warna dan teks legenda yang diedit di CMS.
class TajwidHukum {
  const TajwidHukum({
    required this.kode,
    required this.urut,
    required this.light,
    required this.dark,
    required this.judul,
    required this.deskripsi,
  });

  final String kode;
  final int urut;
  final Color light;
  final Color dark;
  final String judul;
  final String deskripsi;

  static Color? _hex(Object? v) {
    final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
    return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }

  static TajwidHukum? fromJson(Object? j) {
    if (j is! Map) return null;
    final l = _hex(j['warna_terang']);
    final d = _hex(j['warna_gelap']);
    final urut = j['urut'];
    if (l == null || d == null || urut is! int) return null;
    return TajwidHukum(
      kode: '${j['kode']}',
      urut: urut,
      light: l,
      dark: d,
      judul: '${j['judul'] ?? ''}',
      deskripsi: '${j['deskripsi'] ?? ''}',
    );
  }
}

/// Anotasi satu ayat dari server (hasil verifikasi di CMS). Dipakai hanya bila
/// [panjang] sama dengan panjang teks ayat di perangkat; kalau tidak, mesin lokal.
class TajwidAyat {
  const TajwidAyat(this.panjang, this.spans);
  final int panjang;
  final List<TajwidSpan> spans;

  /// `anotasi` = "mulai,akhir,urut;..."; potongan yang rusak membatalkan seluruh ayat.
  static TajwidAyat? parse(Object? panjang, Object? anotasi) {
    if (panjang is! int || anotasi is! String) return null;
    final out = <TajwidSpan>[];
    var last = 0;
    if (anotasi.isNotEmpty) {
      for (final part in anotasi.split(';')) {
        final f = part.split(',');
        if (f.length != 3) return null;
        final s = int.tryParse(f[0]);
        final e = int.tryParse(f[1]);
        final u = int.tryParse(f[2]);
        if (s == null || e == null || u == null) return null;
        if (s < last || e <= s || e > panjang) return null;
        final rule = Tajwid.ruleForUrut(u);
        last = e;
        if (rule != null) out.add(TajwidSpan(s, e, rule));
      }
    }
    return TajwidAyat(panjang, out);
  }
}

class _Cl {
  _Cl(this.start, this.end, this.base, this.marks, this.word);
  final int start;
  final int end;
  final int base;
  final Set<int> marks;
  final int word;
  bool get isLetter => Tajwid._isLetter(base);
  bool has(int m) => marks.contains(m);
  bool get shadda => has(0x651);
  bool get sukun => has(0x652);
  bool get tanwin => has(0x64B) || has(0x64C) || has(0x64D);
  bool get hamzaType =>
      base == 0x621 ||
      base == 0x623 ||
      base == 0x624 ||
      base == 0x625 ||
      base == 0x626 ||
      has(0x654) ||
      has(0x655);
}

/// Mesin tajwid atas teks ayat Kemenag apa adanya (tanpa mengubah satu huruf
/// pun): hukum dideteksi dari tanda baca yang sudah ada di teks (sukun,
/// tasydid, tanwin, mad, mim kecil iqlab), jadi hasilnya sama di semua layar
/// dan tidak butuh data tambahan dari server.
///
/// Cakupan: ghunnah, ikhfa, idgham bi/bila ghunnah, iqlab, ikhfa syafawi dan
/// idgham mimi, qalqalah (termasuk ketika waqaf di akhir ayat), mad asli,
/// mad wajib/jaiz (4-5 harakat), mad lazim (6), mad 'arid lissukun dan lam
/// syamsiyah. Hukum yang bergantung pada tempat berhenti di tengah ayat atau
/// pada qiraat lain tidak ditandai.
class Tajwid {
  Tajwid._();

  static final Map<String, List<TajwidSpan>> _cache = {};

  // Hukum dari server (warna/legenda/aktif). Kosong = bawaan di kode.
  static Map<TajwidRule, TajwidHukum> _hukum = {};
  static Map<int, TajwidRule> _byUrut = {};

  /// Terapkan daftar hukum aktif dari server. Kode yang tidak dikenal diabaikan;
  /// hukum yang tidak ada di daftar (nonaktif) tidak diwarnai dan hilang dari legenda.
  static void configure(List<TajwidHukum> list) {
    final byKey = {for (final r in TajwidRule.values) r.key: r};
    final h = <TajwidRule, TajwidHukum>{};
    final u = <int, TajwidRule>{};
    for (final x in list) {
      final r = byKey[x.kode];
      if (r != null) {
        h[r] = x;
        u[x.urut] = r;
      }
    }
    if (h.isEmpty) return;
    _hukum = h;
    _byUrut = u;
  }

  /// Kembali ke bawaan (untuk tes).
  static void resetConfig() {
    _hukum = {};
    _byUrut = {};
  }

  static bool isActive(TajwidRule r) => _hukum.isEmpty || _hukum.containsKey(r);

  /// Hukum yang tampil di legenda, urut menurut server.
  static List<TajwidRule> get visibleRules => _hukum.isEmpty
      ? TajwidRule.values
      : (_hukum.entries.toList()..sort((a, b) => a.value.urut.compareTo(b.value.urut)))
          .map((e) => e.key)
          .toList();

  /// `urut` di anotasi server -> hukum. Tanpa konfigurasi: urutan enum + 1 (sama dengan seed).
  static TajwidRule? ruleForUrut(int urut) {
    if (_byUrut.isNotEmpty) return _byUrut[urut];
    return urut >= 1 && urut <= TajwidRule.values.length
        ? TajwidRule.values[urut - 1]
        : null;
  }

  static bool _isLetter(int c) =>
      (c >= 0x621 && c <= 0x64A) || c == 0x671 || c == 0x6D5;

  static bool _isCombining(int c) =>
      (c >= 0x64B && c <= 0x65F) ||
      c == 0x670 ||
      (c >= 0x6D6 && c <= 0x6DC) ||
      (c >= 0x6DF && c <= 0x6E4) ||
      c == 0x6E7 ||
      c == 0x6E8 ||
      (c >= 0x6EA && c <= 0x6ED) ||
      (c >= 0x8D3 && c <= 0x8FF);

  static const _ikhfa = {
    0x62A, 0x62B, 0x62C, 0x62F, 0x630, 0x632, 0x633, //
    0x634, 0x635, 0x636, 0x637, 0x638, 0x641, 0x642, 0x643,
  };
  static const _qalqalah = {0x642, 0x637, 0x628, 0x62C, 0x62F};
  static const _shamsiyah = {
    0x62A, 0x62B, 0x62F, 0x630, 0x631, 0x632, 0x633, //
    0x634, 0x635, 0x636, 0x637, 0x638, 0x644, 0x646,
  };

  static List<_Cl> _clusters(String t) {
    final out = <_Cl>[];
    var word = 0;
    var i = 0;
    while (i < t.length) {
      final c = t.codeUnitAt(i);
      var j = i + 1;
      final marks = <int>{};
      while (j < t.length && _isCombining(t.codeUnitAt(j))) {
        marks.add(t.codeUnitAt(j));
        j++;
      }
      if (c == 0x20) word++;
      out.add(_Cl(i, j, c, marks, word));
      i = j;
    }
    return out;
  }

  /// Hukum tajwid pada satu ayat, urut menurut posisi.
  static List<TajwidSpan> analyze(String text) =>
      _cache.putIfAbsent(text, () => _analyze(text));

  static List<TajwidSpan> _analyze(String text) {
    // Hanya gugus huruf; tatwil dan tanda lain tidak memutus kata.
    final l = _clusters(text).where((c) => c.isLetter).toList();
    final rule = <int, TajwidRule>{}; // indeks di l -> hukum
    void put(int k, TajwidRule r) => rule.putIfAbsent(k, () => r);
    _Cl? at(int k) => k >= 0 && k < l.length ? l[k] : null;

    for (var k = 0; k < l.length; k++) {
      final c = l[k];

      // Nun sukun / tanwin / iqlab.
      final nunSukun =
          c.base == 0x646 && !c.shadda && (c.sukun || c.has(0x6E2));
      final nunation = c.tanwin;
      if (nunSukun || nunation) {
        var tail = k; // huruf terakhir pembawa tanda (alif penyangga iqlab)
        final nx = at(k + 1);
        if (nunation &&
            nx != null &&
            nx.word == c.word &&
            nx.base == 0x627 &&
            (nx.marks.isEmpty || nx.has(0x6E2))) {
          tail = k + 1;
        }
        final nl = at(tail + 1);
        if (nl != null) {
          final same = nl.word == l[tail].word;
          final b = nl.base;
          TajwidRule? r;
          var both = false;
          if (b == 0x628) {
            r = TajwidRule.iqlab;
          } else if ((b == 0x64A || b == 0x648 || b == 0x646 || b == 0x645) &&
              !same &&
              nl.shadda) {
            r = TajwidRule.idghamGhunnah;
            both = true;
          } else if ((b == 0x644 || b == 0x631) && !same && nl.shadda) {
            r = TajwidRule.idghamBilaGhunnah;
            both = true;
          } else if (_ikhfa.contains(b)) {
            r = TajwidRule.ikhfa;
          }
          if (r != null) {
            for (var m = k; m <= tail; m++) {
              put(m, r);
            }
            if (both) put(tail + 1, r);
          }
        }
      }

      // Mim sukun: ikhfa syafawi (sebelum ba) dan idgham mimi (sebelum mim).
      if (c.base == 0x645 && !c.shadda && c.sukun) {
        final nl = at(k + 1);
        if (nl != null) {
          if (nl.base == 0x628) {
            put(k, TajwidRule.syafawi);
          } else if (nl.base == 0x645 && nl.word != c.word && nl.shadda) {
            put(k, TajwidRule.syafawi);
            put(k + 1, TajwidRule.syafawi);
          }
        }
      }

      // Qalqalah: huruf qalqalah mati, atau di akhir ayat (waqaf).
      if (_qalqalah.contains(c.base)) {
        final last = k == l.length - 1;
        final noVowel = !c.has(0x64E) && !c.has(0x64F) && !c.has(0x650);
        if ((c.sukun && noVowel) || last) {
          put(k, TajwidRule.qalqalah);
        }
      }

      // Lam syamsiyah: alif + lam tanpa harakat + huruf bertasydid.
      if (c.base == 0x644 && c.marks.isEmpty) {
        final p = at(k - 1);
        final n = at(k + 1);
        if (p != null &&
            n != null &&
            (p.base == 0x627 || p.base == 0x671) &&
            p.word == c.word &&
            n.word == c.word &&
            n.shadda &&
            _shamsiyah.contains(n.base)) {
          put(k, TajwidRule.lamSyamsiyah);
        }
      }

      // Mad.
      final signed = c.has(0x653) || c.has(0x6E4);
      final prev = at(k - 1);
      final startOfWord = prev == null || prev.word != c.word;
      var isMadd = signed || c.has(0x670);
      if (!isMadd && !startOfWord) {
        if (c.base == 0x627) {
          // Alif pembawa harakat (alif wasl / hamzah) bukan huruf mad.
          isMadd = prev.has(0x64E) &&
              !c.has(0x64E) &&
              !c.has(0x64F) &&
              !c.has(0x650);
        } else if (c.base == 0x648 && c.sukun) {
          isMadd = prev.has(0x64F) || prev.has(0x657);
        } else if (c.base == 0x64A && c.sukun) {
          isMadd = prev.has(0x650) || prev.has(0x656);
        }
      }
      if (isMadd) {
        // Lewati alif penutup yang tidak dibaca (mis. "قَالُوْٓا").
        var nk = k + 1;
        final a = at(nk);
        if (a != null &&
            a.word == c.word &&
            a.base == 0x627 &&
            a.marks.isEmpty &&
            (c.base == 0x648 || c.base == 0x64A)) {
          nk++;
        }
        final nl = at(nk);
        final sameWord = nl != null && nl.word == c.word;
        final lastOne = sameWord && nk == l.length - 1;
        var r = TajwidRule.maddAsli;
        if (nl != null && nl.hamzaType) {
          r = TajwidRule.maddWajib;
        } else if (sameWord && (nl.shadda || (signed && nl.sukun))) {
          r = TajwidRule.maddLazim;
        } else if (lastOne || (signed && nl == null)) {
          r = TajwidRule.maddArid;
        } else if (signed) {
          r = TajwidRule.maddWajib;
        }
        final ghunnahLetter =
            (c.base == 0x646 || c.base == 0x645) && c.shadda;
        if (!(r == TajwidRule.maddAsli && ghunnahLetter)) put(k, r);
      }

      // Ghunnah: nun / mim bertasydid.
      if ((c.base == 0x646 || c.base == 0x645) && c.shadda) {
        put(k, TajwidRule.ghunnah);
      }
    }

    final spans = <TajwidSpan>[];
    final cl = _clusters(text).where((c) => c.isLetter).toList();
    final ks = rule.keys.toList()..sort();
    for (final k in ks) {
      final c = cl[k];
      final r = rule[k]!;
      final prev = spans.isNotEmpty ? spans.last : null;
      if (prev != null && prev.rule == r && prev.end == c.start) {
        spans[spans.length - 1] = TajwidSpan(prev.start, c.end, r);
      } else {
        spans.add(TajwidSpan(c.start, c.end, r));
      }
    }
    return spans;
  }

  /// [text] sebagai `TextSpan` berwarna per hukum tajwid. [recognizer] dan
  /// [background] dipasang di setiap potongan karena anak `TextSpan` tidak
  /// mewarisinya.
  static List<InlineSpan> spans(
    String text, {
    required bool dark,
    GestureRecognizer? recognizer,
    Color? background,
    TajwidAyat? remote,
  }) {
    final out = <InlineSpan>[];
    var pos = 0;
    TextStyle? style(Color? c) => (c == null && background == null)
        ? null
        : TextStyle(color: c, backgroundColor: background);
    void plain(int to) {
      if (to > pos) {
        out.add(TextSpan(
            text: text.substring(pos, to),
            recognizer: recognizer,
            style: style(null)));
      }
    }

    final source = remote != null && remote.panjang == text.length
        ? remote.spans
        : analyze(text);
    for (final s in source) {
      if (!isActive(s.rule)) continue;
      plain(s.start);
      out.add(TextSpan(
          text: text.substring(s.start, s.end),
          recognizer: recognizer,
          style: style(s.rule.color(dark))));
      pos = s.end;
    }
    plain(text.length);
    return out;
  }
}
