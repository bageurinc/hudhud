import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/core/gamification/challenges.dart';
import 'package:masjid_app/core/gamification/history.dart';
import 'package:masjid_app/core/gamification/league_models.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Jumat, 18 Des 2026.
  final now = DateTime(2026, 12, 18, 20);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  test('membatalkan check-in sholat mengembalikan XP dan streak', () {
    final yesterday = DateTime(2026, 12, 17, 20);
    final y = DailyProgressNotifier(clock: () => yesterday);
    y.markPrayer(1);
    expect(y.state.streak, 1);

    final n = DailyProgressNotifier(clock: () => now);
    final xpBefore = n.state.totalXp;
    n.markPrayer(2);
    expect(n.state.streak, 2);
    n.unmarkPrayer(2);
    expect(n.state.totalXp, xpBefore);
    expect(n.state.streak, 1);
    expect(n.state.prayersDone, isEmpty);
    expect(PreferencesService.getString(DailyProgressNotifier.kStreakDay),
        '2026-12-17');
    // Tandai ulang tetap benar.
    n.markPrayer(2);
    expect(n.state.streak, 2);
  });

  test('XP per hari dan aktivitas tercatat untuk sinkron', () {
    final n = DailyProgressNotifier(clock: () => now);
    n.markPrayer(1);
    n.completeMission('quran');
    expect(n.markAct('mulk'), isTrue);
    expect(n.markAct('mulk'), isFalse);
    n.unmarkPrayer(1);

    final r = GamificationHistory.read('2026-12-18');
    expect(r.xp, 20);
    expect(r.missions, {'quran'});
    expect(r.prayers, isEmpty);
    expect(r.acts, {'mulk'});

    final payload = buildProgressPayload(now);
    expect(payload['total_xp'], 20);
    expect(payload['streak'], 1);
    expect(payload['streak_day'], '2026-12-18');
    final days = payload['days'] as List;
    expect(days, hasLength(1));
    expect((days.first as Map)['acts'], ['mulk']);
  });

  test('tilawah halaman Al-Mulk mencatat aktivitas mulk', () {
    final daily = DailyProgressNotifier(clock: () => now);
    final t = TilawahNotifier(
      clock: () => now,
      onSurahs: (s) {
        if (s.contains(67)) daily.markAct('mulk');
      },
    );
    t.markPage(562); // awal Al-Mulk
    expect(daily.state.hasAct('mulk'), isTrue);
  });

  test('gabung progres server: ambil yang terbesar dan satukan catatan harian',
      () {
    SharedPreferences.setMockInitialValues({
      'hh_total_xp': 50,
      'hh_streak_count': 2,
      'hh_streak_day': '2026-12-17',
      'hh_missions_2026-12-18': 'quran',
      'hh_xp_day_2026-12-18': 20,
    });
    return PreferencesService.init().then((_) {
      mergeServerProgress({
        'total_xp': 400,
        'streak': 9,
        'streak_day': '2026-12-18',
        'longest_streak': 12,
        'stats': {'khatam_done': 1, 'max_tier': 2},
        'days': [
          {
            'day': '2026-12-18',
            'xp': 10,
            'missions': ['dzikir_pagi'],
            'prayers': [1, 2],
            'acts': ['mulk'],
          },
          {
            'day': '2026-12-16',
            'xp': 70,
            'missions': [],
            'prayers': [],
            'acts': []
          },
        ],
      });
      expect(PreferencesService.getInt('hh_total_xp'), 400);
      expect(PreferencesService.getInt('hh_streak_count'), 9);
      expect(PreferencesService.getInt(TilawahNotifier.kKhatamDone), 1);
      expect(PreferencesService.getInt(BadgeStats.kMaxTier), 2);
      expect(PreferencesService.getInt(BadgeStats.kLongestStreak), 12);
      final today = GamificationHistory.read('2026-12-18');
      expect(today.xp, 20);
      expect(today.missions, {'quran', 'dzikir_pagi'});
      expect(today.prayers, {1, 2});
      expect(today.acts, {'mulk'});
      expect(GamificationHistory.read('2026-12-16').xp, 70);

      // Server lebih kecil tidak menimpa lokal.
      mergeServerProgress(
          {'total_xp': 5, 'streak': 1, 'streak_day': '2026-12-01'});
      expect(PreferencesService.getInt('hh_total_xp'), 400);
      expect(PreferencesService.getInt('hh_streak_count'), 9);
    });
  });

  test('lencana dihitung dari riwayat lokal', () {
    for (var i = 0; i < 30; i++) {
      final d = dayKey(now.subtract(Duration(days: i)));
      PreferencesService.setString('hh_prayers_$d', '1,2,3,4,5');
      if (i < 4) PreferencesService.setString('hh_acts_$d', 'subuh_jamaah');
    }
    final stats = BadgeStats.fromLocal(
        now: now, khatamDone: 1, juz30Surahs: 12, currentStreak: 13);
    final list = Badges.evaluate(stats);
    BadgeProgress b(String id) => list.firstWhere((x) => x.def.id == id);

    expect(b('sholat_tepat').value, 30);
    expect(b('sholat_tepat').level, 2);
    expect(b('sholat_tepat').target, 100);
    expect(b('khatam1').earned, isTrue);
    expect(b('khatam3').earned, isFalse);
    expect(b('subuh10').value, 4);
    expect(b('streak7').earned, isTrue);
    expect(b('streak30').fraction, closeTo(13 / 30, 1e-9));
    expect(b('juz30').started, isTrue);
    expect(b('sedekah').started, isFalse);
    expect(PreferencesService.getInt(BadgeStats.kLongestStreak), 13);
  });

  test('tantangan pekanan: progres, ikut, dan klaim XP sekali', () {
    // Senin 14 Des s.d. Jumat 18 Des: Al-Mulk dibaca 3 malam.
    for (final d in ['2026-12-14', '2026-12-15', '2026-12-16']) {
      PreferencesService.setString('hh_acts_$d', 'mulk');
    }
    var p = Challenges.progress(Challenges.mulk, now);
    expect(p.week, DateTime(2026, 12, 14));
    expect(p.doneDays, {0, 1, 2});
    expect(p.joined, isFalse);

    Challenges.join(Challenges.mulk.id, now);
    expect(Challenges.progress(Challenges.mulk, now).joined, isTrue);

    var xp = 0;
    expect(Challenges.claimCompleted(now, (v) => xp += v), isEmpty);

    // Sedekah Jumat: target 1, langsung selesai.
    Challenges.join('sedekah_jumat', now);
    PreferencesService.setString('hh_acts_2026-12-18', 'sedekah');
    final claimed = Challenges.claimCompleted(now, (v) => xp += v);
    expect(claimed.map((c) => c.id), ['sedekah_jumat']);
    expect(xp, 50);
    expect(Challenges.claimCompleted(now, (v) => xp += v), isEmpty);
    expect(xp, 50);

    p = Challenges.progress(Challenges.mulk, DateTime(2026, 12, 21, 8));
    expect(p.joined, isFalse, reason: 'pekan baru, belum ikut');
    expect(p.count, 0);
  });

  test('model Liga dari JSON', () {
    final info = LeagueInfo.fromJson({
      'week': '2026-12-14',
      'ends_at': '2026-12-20T17:00:00.000Z',
      'tier': 2,
      'promote_count': 7,
      'demote_count': 0,
      'rank': 2,
      'weekly_xp': 860,
      'standings': [
        {
          'user_id': 1,
          'name': 'Aisyah R.',
          'photo': '',
          'xp': 1240,
          'rank': 1,
          'is_me': false
        },
        {
          'user_id': 3,
          'name': 'Gin',
          'photo': '',
          'xp': 860,
          'rank': 2,
          'is_me': true
        },
      ],
    });
    expect(info.tierName, 'Emas');
    expect(info.nextTierName, 'Safir');
    expect(info.standings.first.initials, 'AR');
    expect(
        LeagueStanding.fromJson({'user_id': 0, 'name': 'Tamu (Guest)'})
            .initials,
        'TG');
    expect(info.standings.last.isMe, isTrue);
    expect(info.remaining(DateTime.utc(2026, 12, 17, 13)), '3 hari 4 jam');
    expect(LeagueInfo.fromJson(info.toJson()).weeklyXp, 860);
  });
}
