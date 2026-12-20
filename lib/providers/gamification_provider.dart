import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/core/gamification/challenges.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';

/// Jam untuk layar gamifikasi (dapat diganti di tes/screenshot).
final gamificationClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Semua lencana beserta progresnya, dihitung ulang saat progres berubah.
final badgesProvider = Provider<List<BadgeProgress>>((ref) {
  final daily = ref.watch(dailyProgressProvider);
  final tilawah = ref.watch(tilawahProvider);
  final now = ref.watch(gamificationClockProvider)();
  final stats = BadgeStats.fromLocal(
    now: now,
    khatamDone: tilawah.khatamDone,
    juz30Surahs:
        [for (var s = 78; s <= 114; s++) s].where(tilawah.isSurahDone).length,
    currentStreak: daily.streak,
  );
  final list = Badges.evaluate(stats);
  Badges.stampEarned(list, daily.date);
  return Badges.evaluate(stats);
});

/// Tantangan pekan ini beserta progresnya.
final challengesProvider = Provider<List<ChallengeProgress>>((ref) {
  ref.watch(dailyProgressProvider);
  ref.watch(challengeRevisionProvider);
  final now = ref.watch(gamificationClockProvider)();
  return [for (final c in Challenges.all) Challenges.progress(c, now)];
});

/// Naikkan untuk memuat ulang tantangan (mis. setelah ikut tantangan).
final challengeRevisionProvider = StateProvider<int>((ref) => 0);
