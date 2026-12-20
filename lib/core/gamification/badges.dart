import 'package:flutter/material.dart';
import 'package:masjid_app/core/gamification/history.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

enum BadgeCategory {
  sholat('Sholat'),
  quran("Qur'an"),
  dzikir('Dzikir'),
  lainnya('Lainnya');

  const BadgeCategory(this._label);
  final String _label;

  String get label => tOr('liga.category.$name', _label);
}

/// Gaya warna lencana (sesuai Stitch: emas, hijau tosca, terakota).
enum BadgeTone { gold, teal, terracotta }

/// Definisi satu lencana. [levels] berisi target per level (naik bertahap).
class BadgeDef {
  const BadgeDef({
    required this.id,
    required String title,
    required this.icon,
    required this.category,
    required this.tone,
    required this.levels,
    required this.describe,
    String unit = 'kali',
  })  : defaultTitle = title,
        _unit = unit;

  final String id;

  /// Satuan progres untuk teks "Tinggal N {unit} lagi".
  final String _unit;
  String get unit => tOr('liga.unit.$_unit', _unit);

  /// Judul bahasa Indonesia; [title] mengikuti bahasa aktif.
  final String defaultTitle;
  String get title => tOr('liga.badge.$id', defaultTitle);
  final IconData icon;
  final BadgeCategory category;
  final BadgeTone tone;
  final List<int> levels;

  /// Kalimat syarat untuk target [target].
  final String Function(int target) describe;
}

/// Lencana dengan progres saat ini.
class BadgeProgress {
  const BadgeProgress(this.def, this.value, {this.earnedOn});

  final BadgeDef def;
  final int value;

  /// Tanggal (yyyy-mm-dd) pertama kali level 1 diraih, bila tercatat.
  final String? earnedOn;

  /// Level yang sudah diraih (0 = belum).
  int get level => def.levels.where((t) => value >= t).length;
  bool get earned => level > 0;
  bool get maxed => level == def.levels.length;
  bool get started => value > 0;

  /// Target level berikutnya (atau level terakhir bila sudah maksimal).
  int get target => maxed ? def.levels.last : def.levels[level];

  /// Target level yang sedang ditampilkan: level teraih tertinggi, atau
  /// level pertama bila belum diraih.
  int get shownTarget => earned ? def.levels[level - 1] : def.levels.first;

  double get fraction => (value / target).clamp(0, 1).toDouble();
}

/// Angka mentah untuk menghitung lencana.
class BadgeStats {
  const BadgeStats({
    this.fullPrayerDays = 0,
    this.subuhJamaah = 0,
    this.dzikirSessions = 0,
    this.haditsDays = 0,
    this.sedekah = 0,
    this.khatamDone = 0,
    this.juz30Surahs = 0,
    this.longestStreak = 0,
    this.currentStreak = 0,
    this.maxTier = 0,
  });

  final int fullPrayerDays;
  final int subuhJamaah;
  final int dzikirSessions;
  final int haditsDays;
  final int sedekah;
  final int khatamDone;
  final int juz30Surahs;
  final int longestStreak;
  final int currentStreak;
  final int maxTier;

  /// Kunci prefs untuk streak terpanjang dan tier Liga tertinggi.
  static const kLongestStreak = 'hh_longest_streak';
  static const kMaxTier = 'hh_league_max_tier';

  /// Hitung dari riwayat lokal [GamificationHistory.lookbackDays] hari.
  factory BadgeStats.fromLocal({
    required DateTime now,
    required int khatamDone,
    required int juz30Surahs,
    required int currentStreak,
  }) {
    var full = 0, subuh = 0, dzikir = 0, hadits = 0, sedekah = 0;
    for (final r
        in GamificationHistory.recent(now, GamificationHistory.lookbackDays)) {
      if (r.isEmpty) continue;
      if (r.allPrayers) full++;
      if (r.acts.contains('subuh_jamaah')) subuh++;
      if (r.acts.contains('sedekah')) sedekah++;
      if (r.missions.contains('dzikir_pagi')) dzikir++;
      if (r.missions.contains('dzikir_petang')) dzikir++;
      if (r.missions.contains('hadits')) hadits++;
    }
    final stored = PreferencesService.getInt(kLongestStreak) ?? 0;
    final longest = currentStreak > stored ? currentStreak : stored;
    if (longest != stored) PreferencesService.setInt(kLongestStreak, longest);
    return BadgeStats(
      fullPrayerDays: full,
      subuhJamaah: subuh,
      dzikirSessions: dzikir,
      haditsDays: hadits,
      sedekah: sedekah,
      khatamDone: khatamDone,
      juz30Surahs: juz30Surahs,
      longestStreak: longest,
      currentStreak: currentStreak,
      maxTier: PreferencesService.getInt(kMaxTier) ?? 0,
    );
  }
}

class Badges {
  Badges._();

  static const sholat = BadgeDef(
    id: 'sholat_tepat',
    unit: 'hari',
    title: 'Sholat Tepat Waktu',
    icon: Icons.mosque_outlined,
    category: BadgeCategory.sholat,
    tone: BadgeTone.gold,
    levels: [7, 30, 100],
    describe: _sholat,
  );

  static String _sholat(int n) =>
      i18n('liga.sholat_5_waktu_lengkap_selama', args: {'n': '$n'});

  static final all = <BadgeDef>[
    sholat,
    BadgeDef(
      id: 'khatam1',
      unit: 'khatam',
      title: 'Khatam Pertama',
      icon: Icons.menu_book_outlined,
      category: BadgeCategory.quran,
      tone: BadgeTone.teal,
      levels: const [1],
      describe: (_) => i18n('liga.selesaikan_30_juz_al_qur'),
    ),
    BadgeDef(
      id: 'dzikir100',
      unit: 'sesi',
      title: 'Dzikir 100x',
      icon: Icons.auto_awesome_outlined,
      category: BadgeCategory.dzikir,
      tone: BadgeTone.terracotta,
      levels: const [100],
      describe: (n) =>
          i18n('liga.selesaikan_sesi_dzikir_pagi_petang', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'streak7',
      unit: 'hari',
      title: 'Streak 7 Hari',
      icon: Icons.local_fire_department_outlined,
      category: BadgeCategory.lainnya,
      tone: BadgeTone.gold,
      levels: const [7],
      describe: (n) =>
          i18n('liga.kumpulkan_xp_hari_berturut_turut', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'subuh10',
      unit: 'kali',
      title: 'Subuh Berjamaah 10x',
      icon: Icons.wb_twilight_outlined,
      category: BadgeCategory.sholat,
      tone: BadgeTone.teal,
      levels: const [10],
      describe: (n) =>
          i18n('liga.tandai_sholat_subuh_berjamaah_kali', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'hadits',
      unit: 'hari',
      title: 'Pembaca Hadits',
      icon: Icons.chrome_reader_mode_outlined,
      category: BadgeCategory.lainnya,
      tone: BadgeTone.terracotta,
      levels: const [10],
      describe: (n) =>
          i18n('liga.baca_hadits_pada_hari_berbeda', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'juz30',
      unit: 'surah',
      title: 'Juz 30 Selesai',
      icon: Icons.psychology_outlined,
      category: BadgeCategory.quran,
      tone: BadgeTone.teal,
      levels: const [37],
      describe: (n) => i18n('liga.baca_tuntas_surah_di_juz', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'streak30',
      unit: 'hari',
      title: 'Streak 30 Hari',
      icon: Icons.bolt_outlined,
      category: BadgeCategory.lainnya,
      tone: BadgeTone.terracotta,
      levels: const [30],
      describe: (n) =>
          i18n('liga.kumpulkan_xp_hari_berturut_turut', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'sedekah',
      unit: 'kali',
      title: 'Sedekah Rutin',
      icon: Icons.volunteer_activism_outlined,
      category: BadgeCategory.lainnya,
      tone: BadgeTone.gold,
      levels: const [4],
      describe: (n) =>
          i18n('liga.tandai_sedekah_jumat_kali', args: {'n': '$n'}),
    ),
    BadgeDef(
      id: 'khatam3',
      unit: 'khatam',
      title: 'Khatam 3x',
      icon: Icons.auto_stories_outlined,
      category: BadgeCategory.quran,
      tone: BadgeTone.teal,
      levels: const [3],
      describe: (_) => i18n('liga.khatam_al_qur_an_3'),
    ),
    BadgeDef(
      id: 'liga_berlian',
      unit: 'tingkat',
      title: 'Liga Berlian',
      icon: Icons.diamond_outlined,
      category: BadgeCategory.lainnya,
      tone: BadgeTone.gold,
      levels: const [4],
      describe: (_) => i18n('liga.naik_sampai_liga_berlian'),
    ),
  ];

  static int _value(String id, BadgeStats s) => switch (id) {
        'sholat_tepat' => s.fullPrayerDays,
        'khatam1' || 'khatam3' => s.khatamDone,
        'dzikir100' => s.dzikirSessions,
        'streak7' || 'streak30' => s.longestStreak,
        'subuh10' => s.subuhJamaah,
        'hadits' => s.haditsDays,
        'juz30' => s.juz30Surahs,
        'sedekah' => s.sedekah,
        'liga_berlian' => s.maxTier,
        _ => 0,
      };

  static List<BadgeProgress> evaluate(BadgeStats s) => [
        for (final d in all)
          BadgeProgress(d, _value(d.id, s),
              earnedOn: PreferencesService.getString('hh_badge_at_${d.id}')),
      ];

  /// Catat tanggal raih pertama untuk lencana yang baru diraih.
  static void stampEarned(List<BadgeProgress> list, String today) {
    for (final b in list) {
      final k = 'hh_badge_at_${b.def.id}';
      if (b.earned && PreferencesService.getString(k) == null) {
        PreferencesService.setString(k, today);
      }
    }
  }
}
