import 'package:masjid_app/core/i18n/i18n.dart';

/// Model Liga pekanan dari `GET /league` (lihat backend/src/helpers/league.ts).
class LeagueTier {
  const LeagueTier._();

  static const names = ['Perunggu', 'Perak', 'Emas', 'Safir', 'Berlian'];

  static String name(int tier) {
    final i = tier.clamp(0, names.length - 1);
    return tOr('liga.tier.$i', names[i]);
  }
}

class LeagueStanding {
  const LeagueStanding({
    required this.userId,
    required this.name,
    required this.photo,
    required this.xp,
    required this.rank,
    required this.isMe,
  });

  final int userId;
  final String name;
  final String photo;
  final int xp;
  final int rank;
  final bool isMe;

  /// "Aisyah R." -> "AR", "Hasan" -> "H".
  String get initials {
    final parts = name
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '')
        .split(RegExp(r'\s+'))
      ..removeWhere((e) => e.isEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory LeagueStanding.fromJson(Map<String, dynamic> j) => LeagueStanding(
        userId: _int(j['user_id']),
        name: '${j['name'] ?? 'Pengguna'}',
        photo: '${j['photo'] ?? ''}',
        xp: _int(j['xp']),
        rank: _int(j['rank']),
        isMe: j['is_me'] == true,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'name': name,
        'photo': photo,
        'xp': xp,
        'rank': rank,
        'is_me': isMe,
      };
}

class LeagueInfo {
  const LeagueInfo({
    required this.week,
    required this.endsAt,
    required this.tier,
    required this.promoteCount,
    required this.demoteCount,
    required this.rank,
    required this.weeklyXp,
    required this.standings,
  });

  final String week;
  final DateTime endsAt;
  final int tier;
  final int promoteCount;
  final int demoteCount;
  final int rank;
  final int weeklyXp;
  final List<LeagueStanding> standings;

  String get tierName => LeagueTier.name(tier);
  String? get nextTierName =>
      tier < LeagueTier.names.length - 1 ? LeagueTier.name(tier + 1) : null;
  int get size => standings.length;

  /// "3 hari 4 jam" / "5 jam 12 menit".
  String remaining(DateTime now) {
    var d = endsAt.difference(now);
    if (d.isNegative) d = Duration.zero;
    final days = d.inDays;
    final hours = d.inHours % 24;
    if (days > 0)
      return i18n('liga.hari_jam', args: {'days': '$days', 'hours': '$hours'});
    return i18n('liga.jam_menit',
        args: {'hours': '$hours', 'inMinutes': '${d.inMinutes % 60}'});
  }

  factory LeagueInfo.fromJson(Map<String, dynamic> j) => LeagueInfo(
        week: '${j['week'] ?? ''}',
        endsAt: DateTime.tryParse('${j['ends_at']}') ?? DateTime.now(),
        tier: _int(j['tier']),
        promoteCount: _int(j['promote_count']),
        demoteCount: _int(j['demote_count']),
        rank: _int(j['rank']),
        weeklyXp: _int(j['weekly_xp']),
        standings: [
          for (final s in (j['standings'] as List? ?? const []))
            if (s is Map) LeagueStanding.fromJson(Map<String, dynamic>.from(s)),
        ],
      );

  Map<String, dynamic> toJson() => {
        'week': week,
        'ends_at': endsAt.toUtc().toIso8601String(),
        'tier': tier,
        'promote_count': promoteCount,
        'demote_count': demoteCount,
        'rank': rank,
        'weekly_xp': weeklyXp,
        'standings': [for (final s in standings) s.toJson()],
      };
}

int _int(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
