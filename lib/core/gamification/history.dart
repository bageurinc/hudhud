import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Catatan satu hari dari penyimpanan lokal (dan hasil sinkron server).
class DayRecord {
  const DayRecord({
    required this.day,
    this.xp = 0,
    this.missions = const {},
    this.prayers = const {},
    this.acts = const {},
  });

  final String day;
  final int xp;
  final Set<String> missions;
  final Set<int> prayers;
  final Set<String> acts;

  bool get isEmpty =>
      xp == 0 && missions.isEmpty && prayers.isEmpty && acts.isEmpty;
  bool get allPrayers => prayers.containsAll(const {1, 2, 3, 4, 5});

  Map<String, dynamic> toJson() => {
        'day': day,
        'xp': xp,
        'missions': missions.toList(),
        'prayers': (prayers.toList()..sort()),
        'acts': acts.toList(),
      };
}

/// Pembaca riwayat gamifikasi per tanggal dari SharedPreferences.
class GamificationHistory {
  GamificationHistory._();

  /// Berapa hari ke belakang dihitung untuk lencana.
  static const int lookbackDays = 400;

  static Set<String> _set(String key) =>
      (PreferencesService.getString(key) ?? '')
          .split(',')
          .where((e) => e.isNotEmpty)
          .toSet();

  static DayRecord read(String day) => DayRecord(
        day: day,
        xp: PreferencesService.getInt(DailyProgressNotifier.kDayXp(day)) ?? 0,
        missions: _set(DailyProgressNotifier.kMissions(day)),
        prayers: _set(DailyProgressNotifier.kPrayers(day))
            .map(int.tryParse)
            .whereType<int>()
            .toSet(),
        acts: _set(DailyProgressNotifier.kActs(day)),
      );

  static void write(DayRecord r) {
    PreferencesService.setInt(DailyProgressNotifier.kDayXp(r.day), r.xp);
    PreferencesService.setString(
        DailyProgressNotifier.kMissions(r.day), r.missions.join(','));
    PreferencesService.setString(
        DailyProgressNotifier.kPrayers(r.day), r.prayers.join(','));
    PreferencesService.setString(
        DailyProgressNotifier.kActs(r.day), r.acts.join(','));
  }

  /// Hari-hari [count] terakhir sampai [now], terbaru dulu.
  static Iterable<DayRecord> recent(DateTime now, int count) sync* {
    final base = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < count; i++) {
      yield read(dayKey(base.subtract(Duration(days: i))));
    }
  }

  /// Senin pada pekan yang memuat [now] (jam lokal).
  static DateTime weekStart(DateTime now) {
    final d = DateTime(now.year, now.month, now.day);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }
}
