import 'package:flutter/material.dart';
import 'package:masjid_app/core/gamification/history.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Tantangan pekanan. Progres = jumlah hari di pekan ini (Senin–Minggu)
/// yang memuat [act] (aktivitas) atau [mission] (misi harian).
class ChallengeDef {
  const ChallengeDef({
    required this.id,
    required String title,
    required String description,
    required this.xp,
    required this.target,
    required this.icon,
    required String unit,
    this.act,
    this.mission,
    this.manual = false,
    this.weekday,
  })  : defaultTitle = title,
        defaultDescription = description,
        _unit = unit;

  final String id;

  /// Teks bahasa Indonesia; [title]/[description] mengikuti bahasa aktif.
  final String defaultTitle;
  final String defaultDescription;
  String get title => tOr('liga.challenge.$id.title', defaultTitle);
  String get description =>
      tOr('liga.challenge.$id.description', defaultDescription);
  final int xp;
  final int target;
  final IconData icon;

  /// Satuan progres, mis. "malam" atau "hari".
  final String _unit;
  String get unit => tOr('liga.unit.$_unit', _unit);
  final String? act;
  final String? mission;

  /// Bisa ditandai manual dari layar Tantangan (tidak terdeteksi otomatis).
  final bool manual;

  /// Hanya bisa ditandai pada hari ini (mis. Jumat).
  final int? weekday;
}

class ChallengeProgress {
  const ChallengeProgress({
    required this.def,
    required this.week,
    required this.doneDays,
    required this.joined,
    required this.claimed,
  });

  final ChallengeDef def;
  final DateTime week;

  /// Indeks hari (0 = Senin) yang sudah terpenuhi.
  final Set<int> doneDays;
  final bool joined;
  final bool claimed;

  int get count => doneDays.length;
  bool get complete => count >= def.target;
  double get fraction => (count / def.target).clamp(0, 1).toDouble();
}

class Challenges {
  Challenges._();

  static const mulk = ChallengeDef(
    id: 'mulk7',
    title: 'Al-Mulk 7 Malam',
    description:
        'Baca Surah Al-Mulk setiap malam sebelum tidur selama 7 malam berturut-turut',
    xp: 100,
    target: 7,
    icon: Icons.nightlight_outlined,
    unit: 'malam',
    act: 'mulk',
  );

  static const others = <ChallengeDef>[
    ChallengeDef(
      id: 'subuh5',
      title: 'Subuh Berjamaah 5x',
      description: 'Sholat Subuh berjamaah di masjid 5 kali pekan ini',
      xp: 80,
      target: 5,
      icon: Icons.mosque_outlined,
      unit: 'kali',
      act: 'subuh_jamaah',
      manual: true,
    ),
    ChallengeDef(
      id: 'sedekah_jumat',
      title: 'Sedekah Jumat',
      description: 'Bersedekah pada hari Jumat',
      xp: 50,
      target: 1,
      icon: Icons.volunteer_activism_outlined,
      unit: 'kali',
      act: 'sedekah',
      manual: true,
      weekday: DateTime.friday,
    ),
    ChallengeDef(
      id: 'dzikir_pagi7',
      title: 'Dzikir Pagi 7 Hari',
      description: 'Selesaikan dzikir pagi setiap hari pekan ini',
      xp: 70,
      target: 7,
      icon: Icons.wb_sunny_outlined,
      unit: 'hari',
      mission: 'dzikir_pagi',
    ),
  ];

  static const all = <ChallengeDef>[mulk, ...others];

  static String _weekKey(DateTime week) => dayKey(week);
  static String _kJoined(DateTime week) =>
      'hh_challenges_joined_${_weekKey(week)}';
  static String _kClaimed(String id, DateTime week) =>
      'hh_challenge_claimed_${id}_${_weekKey(week)}';

  static Set<String> joined(DateTime now) => (PreferencesService.getString(
              _kJoined(GamificationHistory.weekStart(now))) ??
          '')
      .split(',')
      .where((e) => e.isNotEmpty)
      .toSet();

  static void join(String id, DateTime now) {
    final week = GamificationHistory.weekStart(now);
    final set = {...joined(now), id};
    PreferencesService.setString(_kJoined(week), set.join(','));
  }

  static ChallengeProgress progress(ChallengeDef def, DateTime now) {
    final week = GamificationHistory.weekStart(now);
    final today = DateTime(now.year, now.month, now.day);
    final done = <int>{};
    for (var i = 0; i < 7; i++) {
      final d = week.add(Duration(days: i));
      if (d.isAfter(today)) break;
      final r = GamificationHistory.read(dayKey(d));
      final ok = (def.act != null && r.acts.contains(def.act)) ||
          (def.mission != null && r.missions.contains(def.mission));
      if (ok) done.add(i);
    }
    return ChallengeProgress(
      def: def,
      week: week,
      doneDays: done,
      joined: joined(now).contains(def.id),
      claimed: PreferencesService.getBool(_kClaimed(def.id, week)) ?? false,
    );
  }

  /// Beri XP untuk tantangan yang diikuti dan sudah selesai (sekali per pekan).
  /// Mengembalikan tantangan yang baru diklaim.
  static List<ChallengeDef> claimCompleted(
      DateTime now, void Function(int xp) addXp) {
    final claimed = <ChallengeDef>[];
    for (final def in all) {
      final p = progress(def, now);
      if (p.joined && p.complete && !p.claimed) {
        PreferencesService.setBool(_kClaimed(def.id, p.week), true);
        addXp(def.xp);
        claimed.add(def);
      }
    }
    return claimed;
  }
}
