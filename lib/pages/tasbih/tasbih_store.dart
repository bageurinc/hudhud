import 'dart:convert';

import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Bacaan tasbih yang bisa dipilih di layar Tasbih.
class TasbihPhrase {
  const TasbihPhrase(this.label, this.arab, this.arti);
  final String label;
  final String arab;

  /// Makna sesuai bahasa aktif (dari backend `GET /doa/tasbih`).
  final String arti;

  factory TasbihPhrase.fromMap(Map<String, dynamic> m) => TasbihPhrase(
      m['label'] as String? ?? '',
      m['arab'] as String? ?? '',
      m['arti'] as String? ?? '');

  static List<TasbihPhrase>? _remote;

  /// Diisi `tasbihFrasaProvider` setelah memuat dari backend (atau cache terakhir).
  static void setRemote(List<TasbihPhrase>? list) =>
      _remote = (list == null || list.length != _fallback.length) ? null : list;

  static List<TasbihPhrase> get all => _remote ?? _fallback;

  // Cadangan Indonesia bila belum pernah berhasil memuat dan offline.
  static const _fallback = <TasbihPhrase>[
    TasbihPhrase('Subhanallah', 'سُبْحَانَ اللّٰهِ', 'Maha Suci Allah'),
    TasbihPhrase(
        'Alhamdulillah', 'اَلْحَمْدُ لِلّٰهِ', 'Segala puji bagi Allah'),
    TasbihPhrase('Allahu Akbar', 'اَللّٰهُ أَكْبَرُ', 'Allah Maha Besar'),
    TasbihPhrase('La ilaha illallah', 'لَا إِلٰهَ إِلَّا اللّٰهُ',
        'Tiada tuhan selain Allah'),
    TasbihPhrase('Astaghfirullah', 'أَسْتَغْفِرُ اللّٰهَ',
        'Aku memohon ampun kepada Allah'),
  ];
}

/// Keadaan penghitung tasbih yang disimpan lokal.
class TasbihSnapshot {
  const TasbihSnapshot({
    this.phrase = 0,
    this.count = 0,
    this.rounds = 0,
    this.target = 100,
    this.vibrate = true,
  });

  final int phrase;

  /// Hitungan di putaran berjalan (0..33).
  final int count;

  /// Putaran 33 yang sudah selesai hari ini.
  final int rounds;

  /// Target total harian.
  final int target;
  final bool vibrate;

  static const int perRound = 33;

  TasbihSnapshot copyWith(
          {int? phrase, int? count, int? rounds, int? target, bool? vibrate}) =>
      TasbihSnapshot(
        phrase: phrase ?? this.phrase,
        count: count ?? this.count,
        rounds: rounds ?? this.rounds,
        target: target ?? this.target,
        vibrate: vibrate ?? this.vibrate,
      );
}

/// Penyimpanan tasbih: keadaan terakhir, total harian, dan riwayat 30 hari.
class TasbihStore {
  TasbihStore._();

  static const _kState = 'hh_tasbih_state';
  static String _kTotal(String day) => 'hh_tasbih_total_$day';

  static TasbihSnapshot load([DateTime? now]) {
    final today = dayKey(now ?? DateTime.now());
    final raw = PreferencesService.getString(_kState);
    if (raw == null) return const TasbihSnapshot();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final sameDay = m['day'] == today;
      return TasbihSnapshot(
        phrase: (m['phrase'] as int? ?? 0)
            .clamp(0, TasbihPhrase.all.length - 1)
            .toInt(),
        count: sameDay ? m['count'] as int? ?? 0 : 0,
        rounds: sameDay ? m['rounds'] as int? ?? 0 : 0,
        target: m['target'] as int? ?? 100,
        vibrate: m['vibrate'] as bool? ?? true,
      );
    } catch (_) {
      return const TasbihSnapshot();
    }
  }

  static void save(TasbihSnapshot s, [DateTime? now]) {
    PreferencesService.setString(
        _kState,
        jsonEncode({
          'day': dayKey(now ?? DateTime.now()),
          'phrase': s.phrase,
          'count': s.count,
          'rounds': s.rounds,
          'target': s.target,
          'vibrate': s.vibrate,
        }));
  }

  static int totalOn(DateTime day) =>
      PreferencesService.getInt(_kTotal(dayKey(day))) ?? 0;

  static void addToday(int delta, [DateTime? now]) {
    final key = _kTotal(dayKey(now ?? DateTime.now()));
    final v = ((PreferencesService.getInt(key) ?? 0) + delta).clamp(0, 1 << 30);
    PreferencesService.setInt(key, v.toInt());
  }

  /// Total per hari, 14 hari terakhir (terbaru dulu).
  static List<(DateTime, int)> history([DateTime? now]) {
    final base = now ?? DateTime.now();
    return [
      for (var i = 0; i < 14; i++)
        (
          base.subtract(Duration(days: i)),
          totalOn(base.subtract(Duration(days: i)))
        ),
    ];
  }
}
