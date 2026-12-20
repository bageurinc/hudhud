import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/worship/worship_share_helper.dart';
import 'package:masjid_app/core/gamification/badges.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/liga/liga_widgets.dart';
import 'package:masjid_app/providers/gamification_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Koleksi lencana (Stitch "Hudhud - Lencana"): lencana pilihan di atas,
/// filter kategori, dan kisi semua lencana.
class LencanaPage extends ConsumerStatefulWidget {
  const LencanaPage({super.key, this.initialId});

  /// Lencana yang ditampilkan di kartu atas (default: Sholat Tepat Waktu).
  final String? initialId;

  @override
  ConsumerState<LencanaPage> createState() => _LencanaPageState();
}

class _LencanaPageState extends ConsumerState<LencanaPage> {
  late String _featured = widget.initialId ?? Badges.sholat.id;
  BadgeCategory? _filter;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(BadgeProgress b) {
    setState(() => _featured = b.def.id);
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final badges = ref.watch(badgesProvider);
    final featured = badges.firstWhere((b) => b.def.id == _featured,
        orElse: () => badges.first);
    final earned = badges.where((b) => b.earned).length;
    final shown = [
      for (final b in badges)
        if (b.def.id != Badges.sholat.id &&
            (_filter == null || b.def.category == _filter))
          b,
    ];
    if (_filter == null || _filter == BadgeCategory.sholat) {
      // Sholat Tepat Waktu juga ada di kisi bila bukan yang tampil di atas.
      final s = badges.firstWhere((b) => b.def.id == Badges.sholat.id);
      if (featured.def.id != s.def.id) shown.insert(0, s);
    }
    shown.removeWhere((b) => b.def.id == featured.def.id);

    // Lencana terdekat untuk diraih (untuk sapaan maskot).
    final nearest = ([...badges.where((b) => !b.maxed && b.started)]
          ..sort((a, b) => (a.target - a.value).compareTo(b.target - b.value)))
        .firstOrNull;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: BerandaColors.surfaceLow,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  LigaBackButton(onPressed: () => context.pop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(i18n('liga.lencana'),
                        style: HudhudPlay.text(22,
                            weight: FontWeight.w800, height: 28 / 22)),
                  ),
                  LigaPill(
                    text: '$earned/${badges.length}',
                    icon: Icons.workspace_premium_outlined,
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
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  _FeaturedCard(badge: featured),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      children: [
                        for (final c in <BadgeCategory?>[
                          null,
                          ...BadgeCategory.values
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _FilterChip(
                              label: c?.label ?? i18n('liga.semua'),
                              selected: _filter == c,
                              onTap: () => setState(() => _filter = c),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ThreeColumnGrid(
                    children: [
                      for (final b in shown)
                        _BadgeCell(badge: b, onTap: () => _select(b)),
                    ],
                  ),
                  if (nearest != null) ...[
                    const SizedBox(height: 24),
                    _MascotHint(badge: nearest),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.badge});
  final BadgeProgress badge;

  @override
  Widget build(BuildContext context) {
    final def = badge.def;
    final levels = def.levels.length;
    final shownLevel = badge.earned ? badge.level : 1;
    final shownTarget = badge.shownTarget;
    final shownValue = math.min(badge.value, shownTarget);
    final hasNext = badge.earned && !badge.maxed;
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          _DiamondEmblem(badge: badge),
          const SizedBox(height: 4),
          Text(def.title,
              textAlign: TextAlign.center,
              style: HudhudPlay.text(22,
                  weight: FontWeight.w800, height: 28 / 22)),
          if (levels > 1) ...[
            const SizedBox(height: 8),
            LigaPill(
              text: i18n('liga.level_dari',
                  args: {'shownLevel': '$shownLevel', 'levels': '$levels'}),
              bg: BerandaColors.tertiaryFixed,
              fg: const Color(0xFF5D4200),
              border: BerandaColors.tertiaryFixedDim,
              size: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
            ),
          ],
          const SizedBox(height: 6),
          Text(def.describe(shownTarget),
              textAlign: TextAlign.center,
              style: HudhudPlay.text(14,
                  color: HudhudPlay.inkMuted, height: 20 / 14)),
          const SizedBox(height: 16),
          Row(
            children: [
              if (badge.earned) ...[
                const Icon(Icons.check_circle_outline,
                    size: 18, color: BerandaColors.secondary),
                const SizedBox(width: 6),
                Text(
                    badge.earnedOn == null
                        ? i18n('liga.diraih')
                        : i18n('liga.diraih_2', args: {
                            'earnedOn': '${formatTanggal(badge.earnedOn!)}'
                          }),
                    style: ligaLabel(12, BerandaColors.secondary)),
              ] else
                Text(
                    badge.started
                        ? i18n('liga.sedang_berjalan')
                        : i18n('liga.belum_dimulai'),
                    style: ligaLabel(12, HudhudPlay.inkMuted)),
              const Spacer(),
              Text('$shownValue/$shownTarget',
                  style: ligaLabel(12, HudhudPlay.ink)),
            ],
          ),
          const SizedBox(height: 8),
          LigaProgressBar(
            value: shownValue / shownTarget,
            height: 12,
            track: BerandaColors.surfaceHigh,
          ),
          if (hasNext) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: BerandaColors.surfaceLow,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.trending_up,
                      size: 18, color: BerandaColors.primary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      i18n('liga.level', args: {
                        'level': '${badge.level + 1}',
                        'target': '${badge.target}',
                        'unit': '${def.unit}',
                        'badge': '${badge.value}',
                        'target2': '${badge.target}'
                      }),
                      style: ligaLabel(12, HudhudPlay.inkMuted),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: PlayButton(
              label: i18n('liga.bagikan'),
              height: 48,
              leading: const Icon(Icons.share_outlined,
                  color: Colors.white, size: 20),
              onPressed: () => WorshipShareHelper.share(
                text: badge.earned
                    ? i18n('liga.alhamdulillah_aku_meraih_lencana_di', args: {
                        'title': '${def.title}',
                        'shownTarget': '${def.describe(shownTarget)}'
                      })
                    : i18n('liga.aku_sedang_mengejar_lencana_di', args: {
                        'title': '${def.title}',
                        'badge': '${badge.value}',
                        'target': '${badge.target}'
                      }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Emblem berbentuk belah ketupat (kotak diputar 45°) seperti Stitch.
class _DiamondEmblem extends StatelessWidget {
  const _DiamondEmblem({required this.badge});
  final BadgeProgress badge;

  @override
  Widget build(BuildContext context) {
    final c = badgeColors(badge.def.tone);
    final earned = badge.earned;
    final fill = earned
        ? (badge.def.tone == BadgeTone.gold
            ? BerandaColors.tertiaryFixedDim
            : c.border)
        : BerandaColors.surfaceHigh;
    final edge = earned
        ? (badge.def.tone == BadgeTone.gold ? const Color(0xFF9A6E00) : c.ring)
        : HudhudPlay.outline;
    return SizedBox(
      width: 160,
      height: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 104,
              height: 104,
              padding: const EdgeInsets.only(bottom: 6, right: 0),
              decoration: BoxDecoration(
                color: edge,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: edge, width: 3),
                ),
              ),
            ),
          ),
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: earned
                  ? (badge.def.tone == BadgeTone.gold
                      ? BerandaColors.tertiaryFixed
                      : c.bg)
                  : Colors.white,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Icon(earned ? badge.def.icon : Icons.lock_outline,
                size: 36, color: earned ? c.fg : HudhudPlay.inkMuted),
          ),
          if (earned) ...[
            const Positioned(
              top: 14,
              right: 22,
              child: Icon(Icons.star_border,
                  size: 16, color: BerandaColors.tertiaryFixedDim),
            ),
            const Positioned(
              bottom: 22,
              left: 24,
              child: Icon(Icons.star_border,
                  size: 12, color: BerandaColors.tertiaryFixedDim),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.only(bottom: selected ? 3 : 0),
            decoration: BoxDecoration(
              color: selected ? BerandaColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Container(
              height: selected ? 33 : 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? BerandaColors.primaryContainer : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: selected
                    ? null
                    : Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Text(label,
                  style: ligaLabel(14, selected ? Colors.white : HudhudPlay.ink,
                      weight: FontWeight.w700)),
            ),
          ),
        ),
      );
}

class _BadgeCell extends StatelessWidget {
  const _BadgeCell({required this.badge, required this.onTap});
  final BadgeProgress badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = !badge.earned && !badge.started;
    final status = badge.earned
        ? i18n('liga.diraih')
        : locked
            ? i18n('liga.terkunci')
            : '${badge.value}/${badge.target}';
    return Semantics(
      button: true,
      label: '${badge.def.title}, $status',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          decoration: BoxDecoration(
            color: locked ? BerandaColors.surfaceLow : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HudhudPlay.outline, width: 2),
          ),
          child: Column(
            children: [
              BadgeMedal(badge: badge, size: 64),
              const SizedBox(height: 10),
              Text(badge.def.title,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style:
                      ligaLabel(12, locked ? HudhudPlay.hint : HudhudPlay.ink)
                          .copyWith(height: 1.2)),
              const SizedBox(height: 4),
              Text(status,
                  style: HudhudPlay.text(12,
                      weight: badge.earned || locked
                          ? FontWeight.w500
                          : FontWeight.w800,
                      color: badge.earned
                          ? BerandaColors.secondary
                          : locked
                              ? HudhudPlay.hint
                              : BerandaColors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MascotHint extends StatelessWidget {
  const _MascotHint({required this.badge});
  final BadgeProgress badge;

  @override
  Widget build(BuildContext context) {
    final left = badge.target - badge.value;
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BerandaColors.tertiaryFixed,
              border:
                  Border.all(color: BerandaColors.tertiaryFixedDim, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                fit: BoxFit.cover),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BerandaColors.surfaceLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Text(
                  i18n('liga.tinggal_lagi_untuk', args: {
                    'left': '$left',
                    'unit': '${badge.def.unit}',
                    'title': '${badge.def.title}'
                  }),
                  style: HudhudPlay.text(14,
                      weight: FontWeight.w700, height: 20 / 14)),
            ),
          ),
        ],
      ),
    );
  }
}
