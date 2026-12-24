import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/sub_header.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/quiz/quiz.dart';
import 'package:masjid_app/core/review/review_prompt.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/kuis_provider.dart';

/// Kuis Islam harian ala Duolingo: 5 soal pilihan ganda per hari, periksa
/// jawaban satu per satu dengan umpan balik, lalu XP, streak kuis, dan
/// ringkasan hasil. XP hanya diberikan sekali per hari.
class KuisPage extends ConsumerStatefulWidget {
  const KuisPage({super.key});

  @override
  ConsumerState<KuisPage> createState() => _KuisPageState();
}

class _KuisPageState extends ConsumerState<KuisPage> {
  int _index = 0;
  int _correct = 0;
  int? _selected;
  bool _checked = false;

  /// Hasil sesi ini (setelah soal terakhir) atau hasil hari ini yang tersimpan.
  (int, int)? _finished;
  int _xpEarned = 0;
  bool _practice = false;

  static const _xpKey = 'kuis';

  @override
  void initState() {
    super.initState();
    _finished = QuizStore.resultOn(DateTime.now());
  }

  void _check(List<QuizQuestion> qs) {
    if (_selected == null || _checked) return;
    final ok = _selected == qs[_index].benar;
    HapticFeedback.selectionClick();
    setState(() {
      _checked = true;
      if (ok) _correct++;
    });
  }

  void _next(List<QuizQuestion> qs) {
    if (_index + 1 < qs.length) {
      setState(() {
        _index++;
        _selected = null;
        _checked = false;
      });
      return;
    }
    _finish(qs.length);
  }

  void _finish(int total) {
    final now = DateTime.now();
    var xp = 0;
    if (!_practice && QuizStore.resultOn(now) == null) {
      QuizStore.save(now, _correct, total);
      final notifier = ref.read(dailyProgressProvider.notifier);
      notifier.markAct('kuis');
      notifier.completeMission('kuis');
      final amount = quizXp(_correct, total);
      if (amount > 0 && notifier.rewardOnce(_xpKey, amount)) xp = amount;
      if (ReviewPrompt.isGoodQuiz(_correct, total)) ReviewPrompt.maybePrompt();
    }
    setState(() {
      _finished = (_correct, total);
      _xpEarned = xp;
    });
  }

  void _restart() => setState(() {
        _practice = true;
        _finished = null;
        _index = 0;
        _correct = 0;
        _selected = null;
        _checked = false;
        _xpEarned = 0;
      });

  @override
  Widget build(BuildContext context) {
    final soal = ref.watch(kuisHarianProvider);
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            HudhudSubHeader(
              title: context.t('kuis.title'),
              subtitle: context.t('kuis.subtitle'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: soal.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => _empty(context),
                data: (qs) {
                  if (_finished != null) return _result(context, qs);
                  if (qs.isEmpty) return _empty(context);
                  return _quiz(context, qs);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 48, color: HudhudPlay.hint),
              const SizedBox(height: 12),
              Text(context.t('kuis.unavailable'),
                  textAlign: TextAlign.center, style: hBody(16)),
              const SizedBox(height: 16),
              PlayButton(
                label: context.t('kuis.retry'),
                onPressed: () => ref.invalidate(kuisHarianProvider),
              ),
            ],
          ),
        ),
      );

  Widget _quiz(BuildContext context, List<QuizQuestion> qs) {
    final q = qs[_index];
    final ok = _selected == q.benar;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              _progressBar(qs.length),
              const SizedBox(height: 16),
              PlayCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HPill(
                      text: tOr('kuis.cat.${q.kategori}', q.kategori),
                      bg: HC.secondaryContainer,
                      fg: HC.onSecondaryContainer,
                      border: HC.secondaryFixedDim,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                    ),
                    const SizedBox(height: 12),
                    Text(q.pertanyaan,
                        key: const ValueKey('kuis-pertanyaan'),
                        style: hHeadline(22)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < q.opsi.length; i++) ...[
                _option(q, i),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        _bottomBar(context, qs, q, ok),
      ],
    );
  }

  Widget _progressBar(int total) => Row(
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: Container(
                height: 10,
                margin: EdgeInsets.only(right: i == total - 1 ? 0 : 6),
                decoration: BoxDecoration(
                  color: i < _index || (i == _index && _checked)
                      ? HudhudPlay.teal
                      : HudhudPlay.outline,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          const SizedBox(width: 12),
          Text('${_index + 1}/$total',
              style: hLabel(14, HudhudPlay.inkMuted)),
        ],
      );

  Widget _option(QuizQuestion q, int i) {
    final selected = _selected == i;
    final isRight = _checked && i == q.benar;
    final isWrong = _checked && selected && i != q.benar;
    final Color border;
    final Color bg;
    if (isRight) {
      border = HudhudPlay.teal;
      bg = HudhudPlay.tealSoft;
    } else if (isWrong) {
      border = HudhudPlay.danger;
      bg = HudhudPlay.dangerSoft;
    } else if (selected) {
      border = HudhudPlay.primary;
      bg = HudhudPlay.primaryFixed;
    } else {
      border = HudhudPlay.outline;
      bg = HudhudPlay.card;
    }
    return Semantics(
      button: true,
      selected: selected,
      label: q.opsi[i],
      child: GestureDetector(
        key: ValueKey('kuis-opsi-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: _checked ? null : () => setState(() => _selected = i),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(HudhudPlay.radiusOption),
            border: Border(
              top: BorderSide(color: border, width: 2),
              left: BorderSide(color: border, width: 2),
              right: BorderSide(color: border, width: 2),
              bottom: BorderSide(color: border, width: 4),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: border, width: 2),
                ),
                child: isRight
                    ? Icon(Icons.check, size: 18, color: HudhudPlay.teal)
                    : isWrong
                        ? Icon(Icons.close, size: 18, color: HudhudPlay.danger)
                        : Text(String.fromCharCode(65 + i),
                            style: hLabel(13, HudhudPlay.inkMuted)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(q.opsi[i],
                    style: HudhudPlay.text(16, weight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(
      BuildContext context, List<QuizQuestion> qs, QuizQuestion q, bool ok) {
    final last = _index + 1 == qs.length;
    final fb = ok ? HudhudPlay.teal : HudhudPlay.danger;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: !_checked
            ? HudhudPlay.background
            : (ok ? HudhudPlay.tealSoft : HudhudPlay.dangerSoft),
        border: Border(top: BorderSide(color: HudhudPlay.outline, width: 2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_checked) ...[
            Row(
              children: [
                Icon(ok ? Icons.check_circle : Icons.cancel, color: fb),
                const SizedBox(width: 8),
                Text(
                    ok
                        ? context.t('kuis.correct')
                        : context.t('kuis.wrong'),
                    key: const ValueKey('kuis-umpan-balik'),
                    style: hHeadline(18, color: fb)),
              ],
            ),
            if (!ok) ...[
              const SizedBox(height: 4),
              Text(
                  context.t('kuis.answer_is',
                      args: {'answer': q.opsi[q.benar]}),
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w700, color: fb)),
            ],
            if (q.penjelasan.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(q.penjelasan, style: hBody(14, color: HudhudPlay.ink)),
            ],
            const SizedBox(height: 12),
          ],
          PlayButton(
            key: const ValueKey('kuis-aksi'),
            label: !_checked
                ? context.t('kuis.check')
                : (last ? context.t('kuis.finish') : context.t('kuis.next')),
            onPressed: !_checked
                ? (_selected == null ? null : () => _check(qs))
                : () => _next(qs),
          ),
        ],
      ),
    );
  }

  Widget _result(BuildContext context, List<QuizQuestion> qs) {
    final (correct, total) = _finished!;
    final streak = QuizStore.streak(DateTime.now());
    final perfect = total > 0 && correct == total;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PlayCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: perfect ? HudhudPlay.goldSoft : HudhudPlay.tealSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: perfect ? HudhudPlay.gold : HudhudPlay.teal,
                      width: 2),
                ),
                child: Icon(
                    perfect ? Icons.emoji_events : Icons.check_rounded,
                    size: 40,
                    color: perfect ? HudhudPlay.gold : HudhudPlay.teal),
              ),
              const SizedBox(height: 16),
              Text(
                  perfect
                      ? context.t('kuis.result_perfect')
                      : context.t('kuis.result_done'),
                  textAlign: TextAlign.center,
                  style: hHeadline(24)),
              const SizedBox(height: 8),
              Text(
                  context.t('kuis.score',
                      args: {'correct': '$correct', 'total': '$total'}),
                  key: const ValueKey('kuis-skor'),
                  style: HudhudPlay.text(32,
                      weight: FontWeight.w800, color: HudhudPlay.primary)),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_xpEarned > 0)
                    HPill(
                      text: context.t('kuis.xp_earned',
                          args: {'xp': '$_xpEarned'}),
                      bg: HC.secondaryContainer,
                      fg: HC.onSecondaryContainer,
                      border: HC.secondaryFixedDim,
                      icon: Icons.bolt,
                      size: 14,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                    ),
                  HPill(
                    text: context.t('kuis.streak_days',
                        args: {'days': '$streak'}),
                    bg: HC.tertiaryFixed,
                    fg: HC.onTertiaryFixed,
                    border: HC.tertiaryFixedDim,
                    icon: Icons.local_fire_department,
                    size: 14,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(context.t('kuis.come_back'),
                  textAlign: TextAlign.center, style: hBody(14)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (qs.isNotEmpty)
          PlayButton(
            variant: PlayButtonVariant.secondary,
            label: context.t('kuis.practice'),
            onPressed: _restart,
          ),
        const SizedBox(height: 12),
        PlayButton(
          label: context.t('kuis.close'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
