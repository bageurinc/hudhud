import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/quiz/quiz.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/pages/kuis/kuis_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/kuis_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<QuizQuestion> _qs() => [
      for (var i = 0; i < 2; i++)
        QuizQuestion.fromMap({
          'id': i + 1,
          'kategori': 'quran',
          'pertanyaan': 'Soal $i',
          'opsi': ['A$i', 'B$i', 'C$i', 'D$i'],
          'benar': 1,
          'penjelasan': 'Karena B',
        })
    ];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  test('XP kuis: per jawaban benar + bonus sempurna', () {
    expect(quizXp(3, 5), 15);
    expect(quizXp(5, 5), 35);
    expect(quizXp(0, 5), 0);
  });

  test('QuizStore menyimpan hasil dan menghitung streak', () {
    final today = DateTime(2026, 12, 24);
    expect(QuizStore.resultOn(today), isNull);
    QuizStore.save(today.subtract(const Duration(days: 1)), 3, 5);
    expect(QuizStore.streak(today), 1);
    QuizStore.save(today, 5, 5);
    expect(QuizStore.resultOn(today), (5, 5));
    expect(QuizStore.streak(today), 2);
    expect(QuizStore.perfectDays(today), 1);
  });

  test('Duha dan Kuis masuk misi harian', () {
    final ids = DailyMission.all.map((m) => m.id);
    expect(ids, containsAll(['duha', 'kuis']));
  });

  testWidgets('menjawab semua soal memberi XP dan menyelesaikan misi kuis',
      (tester) async {
    final container = ProviderContainer(
        overrides: [kuisHarianProvider.overrideWith((ref) async => _qs())]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: KuisPage())));
    await tester.pumpAndSettle();

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('kuis-opsi-1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
      await tester.pump();
      expect(find.text('Benar!'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('kuis-aksi')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('kuis-skor')), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    final p = container.read(dailyProgressProvider);
    expect(p.isMissionDone('kuis'), isTrue);
    expect(p.totalXp, greaterThanOrEqualTo(quizXp(2, 2)));
  });
}
