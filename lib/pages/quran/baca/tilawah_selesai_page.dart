import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Argumen layar Tilawah Selesai.
class TilawahSelesaiArgs {
  const TilawahSelesaiArgs({required this.pages, required this.newBadges});
  final int pages;
  final Set<QuranBadge> newBadges;
}

/// Perayaan target tilawah tercapai (Stitch "Hudhud - Tilawah Selesai").
class TilawahSelesaiPage extends ConsumerWidget {
  const TilawahSelesaiPage({super.key, required this.args, this.today});

  final TilawahSelesaiArgs args;

  /// Untuk tes/screenshot; bawaan `DateTime.now()`.
  final DateTime? today;

  static List<String> get _dayNames =>
      [for (var d = 1; d <= 7; d++) weekdayShort(d)];

  void _close(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(dailyProgressProvider);
    final tilawah = ref.watch(tilawahProvider);
    final now = today ?? DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final badge = args.newBadges.isEmpty ? null : args.newBadges.first;
    final khatam = (tilawah.khatamFraction * 100).floor();

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Stack(children: [
          const Positioned.fill(child: IgnorePointer(child: _Confetti())),
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 160,
                  height: 160,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8C6),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color:
                            BerandaColors.primaryFixedDim.withValues(alpha: .6),
                        width: 2),
                  ),
                  child: Image.asset('assets/img/hudhud/mascot_onboarding.png',
                      fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 24),
              Text(i18n('quran.masya_allah_target_tilawah_tercapai'),
                  textAlign: TextAlign.center,
                  style: HudhudPlay.text(32,
                      weight: FontWeight.w800,
                      height: 38 / 32,
                      letterSpacing: -0.64)),
              const SizedBox(height: 8),
              Text(
                  i18n('quran.kamu_membaca_halaman_hari_ini',
                      args: {'pages': '${args.pages}'}),
                  textAlign: TextAlign.center,
                  style: HudhudPlay.text(16,
                      color: HudhudPlay.inkMuted, height: 24 / 16)),
              const SizedBox(height: 24),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatCard(
                        icon: Icons.diamond_outlined,
                        bg: BerandaColors.tertiaryFixed,
                        fg: BerandaColors.tertiary,
                        text: i18n('quran.xp',
                            args: {'kTilawahTargetXp': '$kTilawahTargetXp'})),
                    const SizedBox(width: 8),
                    _StatCard(
                        icon: Icons.local_fire_department_outlined,
                        bg: BerandaColors.errorContainer,
                        fg: BerandaColors.primary,
                        text: i18n('quran.streak_hari',
                            args: {'streak': '${progress.streak}'})),
                    const SizedBox(width: 8),
                    _StatCard(
                        icon: Icons.auto_stories_outlined,
                        bg: BerandaColors.secondaryContainer,
                        fg: BerandaColors.secondary,
                        text: i18n('quran.khatam_ke', args: {
                          'khatamRound': '${tilawah.khatamRound}',
                          'khatam': '$khatam'
                        })),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PlayCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (var i = 0; i < 7; i++)
                      _DayDot(
                        label: _dayNames[i],
                        state: () {
                          final d = monday.add(Duration(days: i));
                          final key = dayKey(d);
                          if (key == dayKey(now)) return _DayState.today;
                          if (tilawah.days.contains(key)) return _DayState.done;
                          return _DayState.empty;
                        }(),
                      ),
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                        BerandaColors.tertiaryFixed.withValues(alpha: .55),
                        Colors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: BerandaColors.tertiaryFixedDim, width: 2),
                  ),
                  child: Row(children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: BerandaColors.tertiaryFixedDim,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: BerandaColors.tertiary, width: 2),
                      ),
                      child: const Icon(Icons.military_tech_outlined,
                          color: BerandaColors.onTertiaryFixed, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i18n('quran.pencapaian_baru'),
                              style: quranLabel(12, BerandaColors.tertiary)),
                          const SizedBox(height: 2),
                          Text(
                              i18n('quran.lencana',
                                  args: {'label': '${badge.label}'}),
                              style: HudhudPlay.text(18,
                                  weight: FontWeight.w700, height: 24 / 18)),
                        ],
                      ),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 16),
              PlayCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.format_quote_rounded,
                          color: BerandaColors.primary, size: 22),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i18n('quran.sebaik_baik_kalian_adalah_yang'),
                              style: HudhudPlay.text(15, height: 20 / 15)
                                  .copyWith(fontStyle: FontStyle.italic)),
                          const SizedBox(height: 4),
                          Text(i18n('quran.hr_bukhari'),
                              style: quranLabel(12, HudhudPlay.inkMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PlayButton(
                label: i18n('quran.lanjutkan'),
                height: 56,
                fillColor: BerandaColors.secondary,
                edgeColor: BerandaColors.onSecondaryFixedVariant,
                onPressed: () => _close(context),
              ),
              const SizedBox(height: 12),
              PlayButton(
                label: i18n('quran.bagikan_pencapaian'),
                variant: PlayButtonVariant.secondary,
                uppercase: false,
                height: 52,
                gap: 8,
                leading: const Icon(Icons.share_outlined,
                    color: HudhudPlay.ink, size: 22),
                onPressed: () => WorshipShareHelper.share(
                  text: i18n('quran.alhamdulillah_target_tilawah_hari_ini',
                      args: {
                        'pages': '${args.pages}',
                        'streak': '${progress.streak}'
                      }),
                  subject: i18n('quran.target_tilawah_tercapai'),
                ),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.icon,
      required this.bg,
      required this.fg,
      required this.text});

  final IconData icon;
  final Color bg;
  final Color fg;
  final String text;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.only(bottom: 3),
          decoration: BoxDecoration(
            color: HudhudPlay.outline,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Column(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, color: fg, size: 20),
              ),
              const SizedBox(height: 8),
              Text(text,
                  textAlign: TextAlign.center,
                  style: HudhudPlay.text(16,
                      weight: FontWeight.w600, height: 18 / 16)),
            ]),
          ),
        ),
      );
}

enum _DayState { done, today, empty }

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.state});
  final String label;
  final _DayState state;

  @override
  Widget build(BuildContext context) {
    final (fill, border, child) = switch (state) {
      _DayState.done => (
          BerandaColors.secondaryContainer,
          BerandaColors.secondaryFixedDim,
          const Icon(Icons.check_rounded,
              size: 16, color: BerandaColors.secondary) as Widget
        ),
      _DayState.today => (
          BerandaColors.tertiaryFixedDim,
          BerandaColors.tertiary,
          const Icon(Icons.local_fire_department_outlined,
              size: 16, color: BerandaColors.onTertiaryFixed) as Widget
        ),
      _DayState.empty => (
          BerandaColors.surfaceContainer,
          HudhudPlay.outline,
          Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                  color: HudhudPlay.outline, shape: BoxShape.circle))
        ),
    };
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label,
          style: quranLabel(
              12,
              state == _DayState.today
                  ? BerandaColors.primary
                  : HudhudPlay.inkMuted)),
      const SizedBox(height: 8),
      Container(
        width: state == _DayState.today ? 36 : 32,
        height: state == _DayState.today ? 36 : 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 2),
        ),
        child: child,
      ),
    ]);
  }
}

/// Konfeti statis di sekitar maskot.
class _Confetti extends StatelessWidget {
  const _Confetti();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) {
          final w = c.maxWidth;
          Widget piece(double x, double y, double pw, double ph, Color color,
                  {double angle = 0, bool round = false}) =>
              Positioned(
                left: x * w,
                top: y,
                child: Transform.rotate(
                  angle: angle,
                  child: Container(
                    width: pw,
                    height: ph,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(round ? 99 : 3),
                    ),
                  ),
                ),
              );
          return Stack(children: [
            piece(.06, 16, 12, 12, BerandaColors.primaryContainer, angle: .2),
            piece(.2, 40, 10, 10, BerandaColors.tertiaryFixedDim, round: true),
            piece(.1, 96, 8, 16, BerandaColors.secondary,
                angle: .3, round: true),
            piece(.5, 24, 8, 14, BerandaColors.secondary,
                angle: .8, round: true),
            piece(.8, 56, 12, 12, BerandaColors.tertiaryFixedDim, angle: .8),
            piece(.9, 20, 10, 10, BerandaColors.primaryContainer, round: true),
            piece(.88, 112, 12, 8, BerandaColors.primaryContainer,
                angle: -.2, round: true),
          ]);
        },
      );
}
