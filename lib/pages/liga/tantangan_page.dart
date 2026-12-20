import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/gamification/challenges.dart';
import 'package:masjid_app/core/gamification/league_models.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/gamification_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Detail tantangan pekan ini (Stitch "Hudhud - Tantangan"): Al-Mulk 7 Malam
/// dan daftar tantangan lainnya.
class TantanganPage extends ConsumerWidget {
  const TantanganPage({super.key});

  static List<String> get _hari =>
      [for (var d = 1; d <= 7; d++) weekdayShort(d)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(gamificationClockProvider)();
    final list = ref.watch(challengesProvider);
    final mulk = list.firstWhere((c) => c.def.id == Challenges.mulk.id);
    final others = list.where((c) => c.def.id != Challenges.mulk.id).toList();
    final today = DateTime(now.year, now.month, now.day);
    final todayIndex = today.difference(mulk.week).inDays.clamp(0, 6);
    final daysLeft = 7 - todayIndex;
    final reminder = ref.watch(
        appSettingsProvider.select((s) => s.isExtraOn(ExtraReminder.mulk)));

    void join(ChallengeDef def) {
      HapticFeedback.selectionClick();
      Challenges.join(def.id, now);
      ref.read(challengeRevisionProvider.notifier).state++;
      ref.read(progressSyncProvider).syncNow().then((_) {
        if (context.mounted) {
          ref.invalidate(challengeParticipantsProvider(def.id));
        }
      });
    }

    final participants =
        ref.watch(challengeParticipantsProvider(mulk.def.id)).valueOrNull;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  LigaBackButton(onPressed: () => context.pop()),
                  Expanded(
                    child: Text(i18n('liga.tantangan'),
                        textAlign: TextAlign.center,
                        style: HudhudPlay.text(18,
                            weight: FontWeight.w800, height: 24 / 18)),
                  ),
                  LigaPill(
                    text:
                        i18n('liga.sisa_hari', args: {'daysLeft': '$daysLeft'}),
                    icon: Icons.schedule,
                    bg: BerandaColors.tertiaryFixed,
                    fg: BerandaColors.onTertiaryFixed,
                    border: BerandaColors.tertiaryFixedDim,
                    size: 12,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _Hero(progress: mulk),
                  const SizedBox(height: 16),
                  _WeekCard(
                      progress: mulk, todayIndex: todayIndex, labels: _hari),
                  const SizedBox(height: 16),
                  const _Keutamaan(),
                  if (participants != null && participants.count > 0) ...[
                    const SizedBox(height: 16),
                    _Participants(data: participants),
                  ],
                  const SizedBox(height: 24),
                  Text(i18n('liga.tantangan_lainnya'),
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w700, height: 24 / 18)),
                  const SizedBox(height: 8),
                  for (final c in others) ...[
                    _OtherRow(
                      progress: c,
                      now: now,
                      onJoin: () => join(c.def),
                      onMark: () {
                        HapticFeedback.mediumImpact();
                        ref
                            .read(dailyProgressProvider.notifier)
                            .markAct(c.def.act!);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              color: HudhudPlay.background,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: mulk.joined
                        ? PlayButton(
                            label: i18n('liga.baca_al_mulk_sekarang'),
                            height: 52,
                            leading: const Icon(Icons.menu_book_outlined,
                                color: Colors.white, size: 22),
                            onPressed: () => context.push(bacaSurahRoute(67)),
                          )
                        : PlayButton(
                            label: i18n('liga.ikut_tantangan'),
                            height: 52,
                            onPressed: () => join(mulk.def),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(i18n('liga.ingatkan_jam_21_00'),
                          style:
                              HudhudPlay.text(12, color: HudhudPlay.inkMuted)),
                      const SizedBox(width: 8),
                      Switch(
                        value: reminder,
                        activeThumbColor: Colors.white,
                        activeTrackColor: BerandaColors.secondary,
                        onChanged: (v) async {
                          await ref
                              .read(appSettingsProvider.notifier)
                              .setExtra(ExtraReminder.mulk, v);
                          await resyncAdzan(ref);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.progress});
  final ChallengeProgress progress;

  @override
  Widget build(BuildContext context) {
    final def = progress.def;
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF2E3F63),
              border: Border.all(color: HudhudPlay.outline, width: 3),
            ),
            clipBehavior: Clip.antiAlias,
            child: Container(
              margin: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: Color(0xFFFFF8F6)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Image.asset('assets/img/hudhud/night.png',
                    fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(def.title,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(22,
                  weight: FontWeight.w800, height: 28 / 22)),
          const SizedBox(height: 6),
          Text(def.description,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(14,
                  color: HudhudPlay.inkMuted, height: 22 / 14)),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              LigaPill(
                text: i18n('liga.xp', args: {'xp': '${def.xp}'}),
                icon: Icons.bolt_outlined,
                bg: BerandaColors.tertiaryFixed,
                fg: BerandaColors.onTertiaryFixed,
                border: BerandaColors.tertiaryFixedDim,
                size: 12,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              ),
              LigaPill(
                text: progress.claimed
                    ? i18n('liga.selesai')
                    : progress.joined
                        ? i18n('liga.diikuti')
                        : i18n('liga.belum_diikuti'),
                icon: progress.claimed
                    ? Icons.verified_outlined
                    : Icons.shield_outlined,
                bg: BerandaColors.secondaryContainer,
                fg: BerandaColors.onSecondaryFixedVariant,
                border: BerandaColors.secondaryFixedDim,
                size: 12,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard(
      {required this.progress, required this.todayIndex, required this.labels});

  final ChallengeProgress progress;
  final int todayIndex;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(i18n('liga.progres_pekan_ini'),
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w700, height: 24 / 18)),
              ),
              LigaPill(
                text: '${progress.count}/${progress.def.target} '
                    '${progress.def.unit}',
                bg: BerandaColors.secondaryContainer.withValues(alpha: 0.5),
                fg: BerandaColors.secondary,
                size: 14,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                _DayDot(
                  label: labels[i],
                  done: progress.doneDays.contains(i),
                  today: i == todayIndex,
                  future: i > todayIndex,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot(
      {required this.label,
      required this.done,
      required this.today,
      required this.future});

  final String label;
  final bool done;
  final bool today;
  final bool future;

  @override
  Widget build(BuildContext context) {
    Widget dot;
    if (done) {
      dot = const Raised(
        size: 40,
        fill: BerandaColors.secondary,
        edge: Color(0xFF00473E),
        child: Icon(Icons.check, color: Colors.white, size: 22),
      );
    } else {
      dot = Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: today ? BerandaColors.primaryFixed : BerandaColors.surfaceHigh,
          border: Border.all(
              color:
                  today ? BerandaColors.primaryContainer : HudhudPlay.outline,
              width: 2),
        ),
        child: Icon(Icons.nightlight_outlined,
            size: 20,
            color: today ? BerandaColors.primaryContainer : HudhudPlay.hint),
      );
    }
    final color = today && !done
        ? BerandaColors.primaryContainer
        : (future ? HudhudPlay.hint : HudhudPlay.inkMuted);
    return Column(
      children: [
        dot,
        const SizedBox(height: 4),
        Text(label,
            style: HudhudPlay.text(12,
                weight: today ? FontWeight.w800 : FontWeight.w700,
                color: color)),
      ],
    );
  }
}

class _Keutamaan extends StatelessWidget {
  const _Keutamaan();

  @override
  Widget build(BuildContext context) => PlayCard(
        color: BerandaColors.surfaceLow,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: BerandaColors.tertiaryFixed,
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: BerandaColors.tertiaryFixedDim, width: 2),
              ),
              child: const Icon(Icons.lightbulb_outline,
                  color: BerandaColors.onTertiaryFixed),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('liga.keutamaan'),
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w700, height: 24 / 18)),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: i18n('liga.surah_al_mulk_adalah_pencegah'),
                        style: HudhudPlay.text(14,
                                color: HudhudPlay.inkMuted, height: 20 / 14)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                      TextSpan(
                        text: i18n('liga.hr_tirmidzi'),
                        style: HudhudPlay.text(12,
                            weight: FontWeight.w700,
                            color: HudhudPlay.inkMuted),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _OtherRow extends StatelessWidget {
  const _OtherRow({
    required this.progress,
    required this.now,
    required this.onJoin,
    required this.onMark,
  });

  final ChallengeProgress progress;
  final DateTime now;
  final VoidCallback onJoin;
  final VoidCallback onMark;

  static ({Color bg, Color fg}) _tone(String id) => switch (id) {
        'subuh5' => (bg: BerandaColors.primaryFixed, fg: BerandaColors.primary),
        'sedekah_jumat' => (
            bg: BerandaColors.secondaryContainer,
            fg: BerandaColors.secondary
          ),
        _ => (bg: BerandaColors.tertiaryFixed, fg: BerandaColors.tertiary),
      };

  @override
  Widget build(BuildContext context) {
    final def = progress.def;
    final t = _tone(def.id);
    final todayIdx =
        DateTime(now.year, now.month, now.day).difference(progress.week).inDays;
    final doneToday = progress.doneDays.contains(todayIdx);
    final canMarkToday = def.manual &&
        !doneToday &&
        (def.weekday == null || def.weekday == now.weekday);

    Widget action;
    if (!progress.joined) {
      action = _SmallButton(label: i18n('liga.start'), onTap: onJoin);
    } else if (progress.complete) {
      action = const Icon(Icons.check_circle,
          color: BerandaColors.secondary, size: 32);
    } else if (canMarkToday) {
      action =
          _SmallButton(label: i18n('liga.tandai'), onTap: onMark, filled: true);
    } else {
      action = Text('${progress.count}/${def.target}',
          style: ligaLabel(16, BerandaColors.secondary));
    }

    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: t.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(def.icon, color: t.fg, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(def.title,
                    style: HudhudPlay.text(14,
                        weight: FontWeight.w800, height: 18 / 14)),
                const SizedBox(height: 4),
                LigaPill(
                  text: i18n('liga.xp', args: {'xp': '${def.xp}'}),
                  bg: BerandaColors.tertiaryFixed,
                  fg: const Color(0xFF5D4200),
                  size: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(
      {required this.label, required this.onTap, this.filled = false});

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) => PlayButton(
        label: label,
        height: 36,
        padding: 18,
        labelSize: 12,
        variant:
            filled ? PlayButtonVariant.primary : PlayButtonVariant.secondary,
        onPressed: onTap,
      );
}

class _Participants extends StatelessWidget {
  const _Participants({required this.data});
  final ChallengeParticipants data;

  static const _colors = [
    (BerandaColors.secondaryFixed, BerandaColors.secondary),
    (BerandaColors.primaryFixed, BerandaColors.primary),
    (BerandaColors.tertiaryFixed, BerandaColors.tertiary),
    (BerandaColors.surfaceHigh, HudhudPlay.inkMuted),
    (BerandaColors.secondaryContainer, BerandaColors.onSecondaryFixedVariant),
  ];

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(i18n('liga.ikut_bersama'),
                      style: HudhudPlay.text(18,
                          weight: FontWeight.w700, height: 24 / 18)),
                ),
                Text(
                    i18n('liga.orang_ikut_tantangan_ini',
                        args: {'count': '${data.count}'}),
                    style: HudhudPlay.text(12,
                        color: HudhudPlay.inkMuted, height: 16 / 12)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: data.names.length >= 4
                  ? MainAxisAlignment.spaceAround
                  : MainAxisAlignment.start,
              children: [
                for (final (i, n) in data.names.indexed)
                  Padding(
                    padding:
                        EdgeInsets.only(right: data.names.length >= 4 ? 0 : 16),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _colors[i % _colors.length].$1,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: HudhudPlay.outline, width: 2),
                          ),
                          child: Text(
                              LeagueStanding(
                                      userId: 0,
                                      name: n,
                                      photo: '',
                                      xp: 0,
                                      rank: 0,
                                      isMe: false)
                                  .initials,
                              style: ligaLabel(
                                  12, _colors[i % _colors.length].$2)),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 56,
                          child: Text(n,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HudhudPlay.text(11,
                                  color: HudhudPlay.inkMuted)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
}
