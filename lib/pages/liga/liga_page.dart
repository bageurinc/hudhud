import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/core/gamification/challenges.dart';
import 'package:masjid_app/core/gamification/league_models.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/providers/gamification_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Tab Liga (Stitch "Hudhud - Liga"): tingkat liga, papan peringkat pekanan,
/// lencana, dan tantangan pekan ini.
class LigaPage extends ConsumerWidget {
  const LigaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final league = ref.watch(leagueProvider);
    final badges = ref.watch(badgesProvider);
    final mulk = ref
        .watch(challengesProvider)
        .firstWhere((c) => c.def.id == Challenges.mulk.id);
    final now = ref.watch(gamificationClockProvider)();

    Future<void> refresh() async {
      await ref.read(progressSyncProvider).syncNow();
      ref.invalidate(leagueProvider);
      await ref.read(leagueProvider.future).catchError((_) => null);
    }

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: 64,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const SizedBox(width: 40),
                    Expanded(
                      child: Text(i18n('liga.liga'),
                          textAlign: TextAlign.center,
                          style: HudhudPlay.text(22,
                              weight: FontWeight.w800,
                              height: 28 / 22,
                              letterSpacing: -0.2)),
                    ),
                    IconButton(
                      tooltip: i18n('liga.informasi_liga'),
                      onPressed: () => _showInfo(context),
                      icon: Icon(Icons.info_outline,
                          color: HudhudPlay.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: HudhudPlay.primary,
                onRefresh: refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    ...league.when(
                      data: (info) => info == null
                          ? [const _GuestLeague()]
                          : [
                              _LeagueHero(info: info, now: now),
                              const SizedBox(height: 24),
                              _Leaderboard(info: info),
                            ],
                      loading: () => [
                        PlayCard(
                          padding: EdgeInsets.all(40),
                          child: Center(
                            child: CircularProgressIndicator(
                                color: HudhudPlay.primary),
                          ),
                        ),
                      ],
                      error: (e, _) => [_LeagueError(onRetry: refresh)],
                    ),
                    const SizedBox(height: 24),
                    _BadgeSection(badges: badges),
                    const SizedBox(height: 24),
                    _WeeklyChallengeCard(progress: mulk),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void _showInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HudhudPlay.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i18n('liga.cara_kerja_liga'),
                  style: HudhudPlay.text(18, weight: FontWeight.w800)),
              const SizedBox(height: 12),
              for (final line in [
                i18n('liga.kumpulkan_xp_dari_target_harian'),
                i18n('liga.setiap_pekan_senin_minggu_kamu'),
                i18n('liga.t_7_teratas_naik_tingkat_di'),
                i18n('liga.tingkat_perunggu_perak_emas_safir'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 6, right: 8),
                        child: Icon(Icons.circle,
                            size: 6, color: HudhudPlay.primary),
                      ),
                      Expanded(
                        child: Text(line,
                            style: HudhudPlay.text(14,
                                color: HudhudPlay.inkMuted, height: 20 / 14)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tingkat liga

({Color bg, Color fg}) _tierColors(int tier) => switch (tier) {
      0 => (bg: BerandaColors.surfaceContainer, fg: BerandaColors.primary),
      1 => (bg: BerandaColors.surfaceHigh, fg: HudhudPlay.inkMuted),
      2 => (bg: BerandaColors.tertiaryFixed, fg: BerandaColors.tertiary),
      3 => (bg: BerandaColors.secondaryFixed, fg: BerandaColors.secondary),
      _ => (bg: BerandaColors.primaryFixed, fg: BerandaColors.primary),
    };

class _LeagueHero extends StatelessWidget {
  const _LeagueHero({required this.info, required this.now});

  final LeagueInfo info;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final next = info.nextTierName;
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (var t = 0; t < LeagueTier.names.length; t++)
                  _TierShield(tier: t, current: info.tier),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(height: 2, color: BerandaColors.surfaceContainer),
          const SizedBox(height: 12),
          Text(i18n('liga.liga_2', args: {'tierName': '${info.tierName}'}),
              style: HudhudPlay.text(18,
                  weight: FontWeight.w700, height: 24 / 18)),
          const SizedBox(height: 4),
          LigaPill(
            text: i18n('liga.berakhir_dalam',
                args: {'now': '${info.remaining(now)}'}),
            icon: Icons.schedule,
            size: 12,
            bg: BerandaColors.tertiaryFixed.withValues(alpha: 0.5),
            fg: BerandaColors.onTertiaryFixed,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          const SizedBox(height: 8),
          Text(
            next == null
                ? i18n('liga.pertahankan_posisimu_di_liga_tertinggi')
                : i18n('liga.teratas_naik_ke_liga', args: {
                    'promoteCount': '${info.promoteCount}',
                    'next': '$next'
                  }),
            style: HudhudPlay.text(12,
                color: HudhudPlay.inkMuted, height: 16 / 12),
          ),
        ],
      ),
    );
  }
}

class _TierShield extends StatelessWidget {
  const _TierShield({required this.tier, required this.current});

  final int tier;
  final int current;

  @override
  Widget build(BuildContext context) {
    final name = LeagueTier.name(tier);
    final icon = tier == 4 ? Icons.diamond_outlined : Icons.shield_outlined;
    if (tier == current) {
      final c = _tierColors(tier);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: c.bg,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: tier == 2
                            ? BerandaColors.tertiaryFixedDim
                            : c.fg.withValues(alpha: 0.4),
                        width: 2),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 2,
                          offset: Offset(0, 1)),
                    ],
                  ),
                  child: Icon(icon, size: 36, color: c.fg),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: c.fg,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child:
                        const Icon(Icons.star, size: 12, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(name, style: ligaLabel(14, c.fg)),
        ],
      );
    }
    final reached = tier < current;
    final c = reached
        ? _tierColors(tier)
        : (bg: BerandaColors.surfaceContainer, fg: HudhudPlay.inkMuted);
    return Opacity(
      opacity: reached ? (tier == 0 ? 0.7 : 0.8) : 0.5,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.bg,
                    shape: BoxShape.circle,
                    border: Border.all(color: HudhudPlay.outline, width: 2),
                  ),
                  child: Icon(icon, size: 20, color: c.fg),
                ),
                if (!reached)
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                          color: HudhudPlay.surface, shape: BoxShape.circle),
                      child: Icon(Icons.lock_outline,
                          size: 12, color: HudhudPlay.inkMuted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(name, style: ligaLabel(12, HudhudPlay.inkMuted)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Papan peringkat

class _Leaderboard extends StatelessWidget {
  const _Leaderboard({required this.info});
  final LeagueInfo info;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    final promote = info.promoteCount;
    final demoteFrom = info.demoteCount > 0 ? info.size - info.demoteCount : -1;
    for (final (i, s) in info.standings.indexed) {
      if (rows.isNotEmpty) {
        final zone = i == promote && promote > 0 && promote < info.size
            ? _ZoneDivider.promote
            : (i == demoteFrom && demoteFrom > 0 ? _ZoneDivider.demote : null);
        rows.add(zone ??
            Container(height: 2, color: BerandaColors.surfaceContainer));
      }
      rows.add(_StandingRow(
        standing: s,
        dim: promote > 0 && i >= promote,
      ));
    }
    if (info.size <= 1) {
      rows.add(Container(height: 2, color: BerandaColors.surfaceContainer));
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Text(
          i18n('liga.grupmu_masih_sepi_peserta_lain'),
          textAlign: TextAlign.center,
          style:
              HudhudPlay.text(12, color: HudhudPlay.inkMuted, height: 16 / 12),
        ),
      ));
    }
    return PlayCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Column(children: rows),
      ),
    );
  }
}

class _ZoneDivider extends StatelessWidget {
  const _ZoneDivider(this.label, this.color, this.bg);

  final String label;
  final Color color;
  final Color bg;

  static _ZoneDivider get promote => _ZoneDivider(
      i18n('liga.zona_promosi'),
      BerandaColors.secondary,
      BerandaColors.secondaryFixed.withValues(alpha: 0.2));
  static _ZoneDivider get demote => _ZoneDivider(
      i18n('liga.zona_degradasi'),
      BerandaColors.error,
      BerandaColors.errorContainer.withValues(alpha: 0.35));

  @override
  Widget build(BuildContext context) => Container(
        color: bg,
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: const Size(double.infinity, 2),
              painter: _DashPainter(color),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
              decoration: BoxDecoration(
                color: HudhudPlay.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: color),
              ),
              child: Text(label, style: ligaLabel(12, color)),
            ),
          ],
        ),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, size.height / 2),
          Offset((x + 6).clamp(0, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.standing, required this.dim});

  final LeagueStanding standing;
  final bool dim;

  static final _avatarCycle = [
    (BerandaColors.secondaryFixed, BerandaColors.onSecondaryContainer),
    (BerandaColors.surfaceContainer, HudhudPlay.ink),
    (Color(0x99FFDEA6), BerandaColors.onTertiaryFixed),
  ];

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final top = s.rank <= 3;
    final medal = switch (s.rank) {
      1 => BerandaColors.tertiary,
      2 => HudhudPlay.inkMuted,
      3 => BerandaColors.primary,
      _ => null,
    };

    final (Color avBg, Color avFg, Color? avBorder) = s.isMe
        ? (BerandaColors.primary, Colors.white, null)
        : switch (s.rank) {
            1 => (
                BerandaColors.tertiaryFixed,
                BerandaColors.onTertiaryFixed,
                BerandaColors.tertiaryFixedDim
              ),
            2 => (
                BerandaColors.surfaceHigh,
                HudhudPlay.ink,
                HudhudPlay.outline
              ),
            3 => (
                BerandaColors.primaryFixed,
                BerandaColors.onPrimaryFixed,
                BerandaColors.primaryFixedDim
              ),
            _ => (
                _avatarCycle[(s.rank - 5) % 3].$1,
                dim ? HudhudPlay.inkMuted : _avatarCycle[(s.rank - 5) % 3].$2,
                null
              ),
          };
    final avatar = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dim && !s.isMe ? BerandaColors.surfaceContainer : avBg,
        shape: BoxShape.circle,
        border: avBorder == null ? null : Border.all(color: avBorder, width: 2),
      ),
      child: Text(s.initials, style: ligaLabel(14, avFg)),
    );

    final rankColor = s.isMe
        ? BerandaColors.primary
        : (medal != null && s.rank != 2 ? medal : HudhudPlay.inkMuted);

    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: s.isMe
          ? BoxDecoration(
              color: BerandaColors.primaryFixed.withValues(alpha: 0.4),
              border: Border.symmetric(
                  horizontal: BorderSide(
                      color: BerandaColors.primaryFixedDim, width: 2)),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text('${s.rank}',
                textAlign: TextAlign.center,
                style: ligaLabel(s.isMe ? 16 : 14, rankColor)),
          ),
          const SizedBox(width: 12),
          avatar,
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    s.name,
                    overflow: TextOverflow.ellipsis,
                    style: s.isMe
                        ? ligaLabel(16, BerandaColors.onPrimaryFixed)
                        : (top
                            ? ligaLabel(14, HudhudPlay.ink)
                            : HudhudPlay.text(14,
                                weight: FontWeight.w700, height: 20 / 14)),
                  ),
                ),
                if (s.isMe) ...[
                  const SizedBox(width: 8),
                  LigaPill(
                    text: i18n('liga.kamu'),
                    bg: BerandaColors.primary,
                    fg: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                ] else if (medal != null) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.military_tech, size: 18, color: medal),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(i18n('liga.xp_2', args: {'xp': '${formatXp(s.xp)}'}),
              style: s.isMe
                  ? ligaLabel(16, BerandaColors.primary)
                  : ligaLabel(14, top ? HudhudPlay.ink : HudhudPlay.inkMuted)),
        ],
      ),
    );
    return Semantics(
      label: i18n('liga.peringkat_xp', args: {
        'rank': '${s.rank}',
        's': '${s.isMe ? 'kamu' : s.name}',
        'xp': '${s.xp}'
      }),
      excludeSemantics: true,
      child: Opacity(opacity: dim && !s.isMe ? 0.8 : 1, child: row),
    );
  }
}

class _GuestLeague extends ConsumerWidget {
  const _GuestLeague();

  @override
  Widget build(BuildContext context, WidgetRef ref) => PlayCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Raised(
              size: 72,
              radius: 20,
              fill: BerandaColors.tertiaryFixedDim,
              edge: BerandaColors.tertiaryStrong,
              child: Icon(Icons.emoji_events_outlined,
                  size: 36, color: BerandaColors.onTertiaryFixed),
            ),
            const SizedBox(height: 16),
            Text(i18n('liga.masuk_untuk_ikut_liga'),
                textAlign: TextAlign.center,
                style: HudhudPlay.text(18, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              i18n('liga.liga_pekanan_dan_cadangan_progres'),
              textAlign: TextAlign.center,
              style: HudhudPlay.text(14,
                  color: HudhudPlay.inkMuted, height: 20 / 14),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: PlayButton(
                label: i18n('liga.masuk_dengan_email'),
                onPressed: () =>
                    ref.read(authNotifierProvider.notifier).logout(),
              ),
            ),
          ],
        ),
      );
}

class _LeagueError extends StatelessWidget {
  const _LeagueError({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 40, color: HudhudPlay.inkMuted),
            const SizedBox(height: 12),
            Text(i18n('liga.liga_belum_bisa_dimuat'),
                style: HudhudPlay.text(16, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(i18n('liga.periksa_koneksi_internet_lalu_coba'),
                textAlign: TextAlign.center,
                style: HudhudPlay.text(14, color: HudhudPlay.inkMuted)),
            const SizedBox(height: 16),
            PlayButton(
              label: i18n('liga.coba_lagi'),
              variant: PlayButtonVariant.secondary,
              onPressed: onRetry,
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// Lencana & tantangan

class _BadgeSection extends StatelessWidget {
  const _BadgeSection({required this.badges});
  final List<BadgeProgress> badges;

  @override
  Widget build(BuildContext context) {
    final earned = badges.where((b) => b.earned).length;
    // Diraih dulu, lalu yang sedang berjalan, lalu terkunci.
    final shown = [...badges]..sort((a, b) {
        int score(BadgeProgress x) => x.earned ? 0 : (x.started ? 1 : 2);
        return score(a).compareTo(score(b));
      });
    void open() => context.push(AppRoutes.lencana);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(i18n('liga.lencana'),
                  style: HudhudPlay.text(18,
                      weight: FontWeight.w700, height: 24 / 18)),
            ),
            GestureDetector(
              onTap: open,
              child: Text('$earned/${badges.length} Terkumpul',
                  style: ligaLabel(12, BerandaColors.primary)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ThreeColumnGrid(
          children: [
            for (final b in shown.take(6))
              LigaBadgeTile(
                  badge: b,
                  onTap: () =>
                      context.push('${AppRoutes.lencana}?id=${b.def.id}')),
          ],
        ),
      ],
    );
  }
}

class _WeeklyChallengeCard extends ConsumerWidget {
  const _WeeklyChallengeCard({required this.progress});
  final ChallengeProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final def = progress.def;
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: HudhudPlay.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: HudhudPlay.outline, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image.asset('assets/img/hudhud/night.png',
                      fit: BoxFit.contain),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(i18n('liga.tantangan_pekan_ini'),
                              style: HudhudPlay.text(18,
                                  weight: FontWeight.w700, height: 24 / 18)),
                        ),
                        const SizedBox(width: 8),
                        LigaPill(
                          text: i18n('liga.xp', args: {'xp': '${def.xp}'}),
                          bg: BerandaColors.tertiaryFixed,
                          fg: BerandaColors.onTertiaryFixed,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(i18n('liga.baca_surah_al_mulk_7'),
                        style: HudhudPlay.text(14,
                            color: HudhudPlay.inkMuted, height: 20 / 14)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(i18n('liga.progres'),
                    style: ligaLabel(12, HudhudPlay.inkMuted)),
              ),
              Text('${progress.count}/${def.target} Malam',
                  style: ligaLabel(12, BerandaColors.secondary)),
            ],
          ),
          const SizedBox(height: 6),
          LigaProgressBar(value: progress.fraction),
          const SizedBox(height: 16),
          PlayButton(
            label: progress.joined
                ? i18n('liga.lihat_tantangan')
                : i18n('liga.ikut_tantangan'),
            height: 52,
            onPressed: () {
              if (!progress.joined) {
                Challenges.join(def.id, ref.read(gamificationClockProvider)());
                ref.read(challengeRevisionProvider.notifier).state++;
                ref.read(progressSyncProvider).schedule(Duration.zero);
              }
              context.push(AppRoutes.tantangan);
            },
          ),
        ],
      ),
    );
  }
}
