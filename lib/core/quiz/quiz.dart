import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';

/// Satu soal pilihan ganda kuis harian (`GET /kuis/harian`).
class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.kategori,
    required this.pertanyaan,
    required this.opsi,
    required this.benar,
    this.penjelasan = '',
  });

  final int id;
  final String kategori;
  final String pertanyaan;
  final List<String> opsi;

  /// Indeks (0-based) pilihan yang benar.
  final int benar;
  final String penjelasan;

  factory QuizQuestion.fromMap(Map<String, dynamic> m) {
    final opsi = (m['opsi'] as List? ?? const []).map((e) => '$e').toList();
    final benar = (m['benar'] as num?)?.toInt() ?? 0;
    return QuizQuestion(
      id: (m['id'] as num?)?.toInt() ?? 0,
      kategori: '${m['kategori'] ?? ''}',
      pertanyaan: '${m['pertanyaan'] ?? ''}',
      opsi: opsi,
      benar: benar.clamp(0, opsi.isEmpty ? 0 : opsi.length - 1).toInt(),
      penjelasan: '${m['penjelasan'] ?? ''}',
    );
  }

  bool get valid => pertanyaan.isNotEmpty && opsi.length >= 2;
}

/// XP kuis harian: [kQuizXpPerCorrect] per jawaban benar, ditambah
/// [kQuizPerfectBonus] bila semua benar. Hanya diberikan sekali per hari.
const int kQuizXpPerCorrect = 5;
const int kQuizPerfectBonus = 10;

int quizXp(int correct, int total) =>
    correct * kQuizXpPerCorrect +
    (total > 0 && correct == total ? kQuizPerfectBonus : 0);

/// Hasil kuis per hari, disimpan lokal (`hh_kuis_<yyyy-mm-dd>` = "benar/total").
class QuizStore {
  QuizStore._();

  static String _key(String day) => 'hh_kuis_$day';

  /// `(benar, total)` untuk [day], atau `null` bila belum dikerjakan.
  static (int, int)? resultOn(DateTime day) {
    final raw = PreferencesService.getString(_key(dayKey(day)));
    if (raw == null) return null;
    final p = raw.split('/');
    final c = p.length == 2 ? int.tryParse(p[0]) : null;
    final t = p.length == 2 ? int.tryParse(p[1]) : null;
    return (c == null || t == null) ? null : (c, t);
  }

  static void save(DateTime day, int correct, int total) =>
      PreferencesService.setString(_key(dayKey(day)), '$correct/$total');

  /// Hari beruntun menyelesaikan kuis, berakhir hari ini (atau kemarin bila
  /// hari ini belum dikerjakan).
  static int streak(DateTime today) {
    var offset = resultOn(today) != null ? 0 : 1;
    var count = 0;
    while (count < 366) {
      final d = today.subtract(Duration(days: offset));
      if (resultOn(d) == null) break;
      count++;
      offset++;
    }
    return count;
  }

  /// Jumlah hari kuis diselesaikan dengan nilai sempurna (untuk lencana).
  static int perfectDays(DateTime today, {int lookBack = 366}) {
    var n = 0;
    for (var i = 0; i < lookBack; i++) {
      final r = resultOn(today.subtract(Duration(days: i)));
      if (r != null && r.$2 > 0 && r.$1 == r.$2) n++;
    }
    return n;
  }
}
