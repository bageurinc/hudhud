import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/review/review_prompt.dart';

void main() {
  final now = DateTime(2026, 12, 24, 10);

  test('tidak muncul di awal pemakaian', () {
    expect(
        ReviewPrompt.shouldPrompt(
            now: now,
            firstOpen: now.subtract(const Duration(days: 1)),
            activeDays: 5,
            lastPrompt: null),
        isFalse);
    expect(
        ReviewPrompt.shouldPrompt(
            now: now,
            firstOpen: now.subtract(const Duration(days: 10)),
            activeDays: 2,
            lastPrompt: null),
        isFalse);
    expect(
        ReviewPrompt.shouldPrompt(
            now: now, firstOpen: null, activeDays: 9, lastPrompt: null),
        isFalse);
  });

  test('muncul setelah cukup lama, lalu dibatasi jeda', () {
    final first = now.subtract(const Duration(days: 10));
    expect(
        ReviewPrompt.shouldPrompt(
            now: now, firstOpen: first, activeDays: 4, lastPrompt: null),
        isTrue);
    expect(
        ReviewPrompt.shouldPrompt(
            now: now,
            firstOpen: first,
            activeDays: 4,
            lastPrompt: now.subtract(const Duration(days: 10))),
        isFalse);
    expect(
        ReviewPrompt.shouldPrompt(
            now: now,
            firstOpen: first,
            activeDays: 4,
            lastPrompt: now.subtract(const Duration(days: 31))),
        isTrue);
  });

  test('skor kuis bagus', () {
    expect(ReviewPrompt.isGoodQuiz(4, 5), isTrue);
    expect(ReviewPrompt.isGoodQuiz(3, 5), isFalse);
    expect(ReviewPrompt.isGoodQuiz(0, 0), isFalse);
  });
}
