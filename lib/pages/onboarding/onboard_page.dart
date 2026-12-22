import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Pilihan target amalan harian di onboarding.
class DailyTargetOption {
  const DailyTargetOption(this.label, this.perDay);
  final String label;
  final int perDay;

  /// Kunci terjemahan nama target, mis. `common.daily_target.rutin`.
  String get labelKey => 'common.daily_target.${label.toLowerCase()}';

  static const all = [
    DailyTargetOption('Santai', 3),
    DailyTargetOption('Rutin', 5),
    DailyTargetOption('Serius', 8),
    DailyTargetOption('Intens', 12),
  ];
}

/// Onboarding Hudhud (Stitch: "Hudhud - Onboarding", versi perbaikan).
class OnboardPage extends StatefulWidget {
  const OnboardPage({super.key});

  @override
  State<OnboardPage> createState() => _OnboardPageState();
}

class _OnboardPageState extends State<OnboardPage> {
  int _target = PreferencesService.dailyTarget;

  void _finish(String mode) {
    PreferencesService.dailyTarget = _target;
    PreferencesService.onboardingCompleted = true;
    context.go('${AppRoutes.auth}?mode=$mode');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onSkip: () => _finish('masuk')),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Image.asset(
                          'assets/img/hudhud/mascot_onboarding.png',
                          height: 260,
                          fit: BoxFit.cover,
                          semanticLabel:
                              i18n('lainnya.hudhud_melambai_di_atas_mushaf'),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          i18n('lainnya.assalamu_alaikum_aku_hudhud'),
                          textAlign: TextAlign.center,
                          style: HudhudPlay.text(32,
                              weight: FontWeight.w800,
                              height: 38 / 32,
                              letterSpacing: -0.64),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          i18n('lainnya.teman_harianmu_untuk_sholat_tepat'),
                          textAlign: TextAlign.center,
                          style: HudhudPlay.text(14,
                              color: HudhudPlay.inkMuted, height: 20 / 14),
                        ),
                        const SizedBox(height: 24),
                        _FeatureRow(
                          icon: Icons.explore_outlined,
                          tile: HudhudPlay.primaryFixed,
                          color: HudhudPlay.primaryEdge,
                          label: i18n('lainnya.pengingat_sholat_arah_kiblat'),
                        ),
                        const SizedBox(height: 8),
                        _FeatureRow(
                          icon: Icons.menu_book_outlined,
                          tile: HudhudPlay.tealSoft,
                          color: HudhudPlay.teal,
                          label: i18n('lainnya.target_tilawah_dzikir_harian'),
                        ),
                        const SizedBox(height: 8),
                        _FeatureRow(
                          icon: Icons.local_fire_department_outlined,
                          tile: HudhudPlay.goldSoft,
                          color: HudhudPlay.gold,
                          label: i18n('lainnya.streak_lencana_liga_mingguan'),
                        ),
                        const SizedBox(height: 24),
                        _TargetPicker(
                          value: _target,
                          onChanged: (v) => setState(() => _target = v),
                        ),
                        const SizedBox(height: 24),
                        PlayButton(
                          label: i18n('lainnya.mulai_sekarang'),
                          height: 52,
                          onPressed: () => _finish('daftar'),
                        ),
                        const SizedBox(height: 8),
                        PlayButton(
                          label: i18n('lainnya.saya_sudah_punya_akun'),
                          height: 54,
                          variant: PlayButtonVariant.secondary,
                          onPressed: () => _finish('masuk'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onSkip});
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Semantics(
            label: i18n('lainnya.langkah_1_dari_3'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: i == 0 ? 30 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color:
                          i == 0 ? HudhudPlay.primaryEdge : HudhudPlay.outline,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            right: 20,
            child: TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                foregroundColor: HudhudPlay.inkMuted,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 48),
              ),
              child: Text(i18n('lainnya.lewati'),
                  style: HudhudPlay.text(16,
                      weight: FontWeight.w700, color: HudhudPlay.inkMuted)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.tile,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color tile;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            PlayIconTile(icon: icon, background: tile, color: color),
            const SizedBox(width: 16),
            Expanded(
              child: Text(label,
                  style: HudhudPlay.text(14, weight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

class _TargetPicker extends StatelessWidget {
  const _TargetPicker({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = DailyTargetOption.all;
    Widget cell(DailyTargetOption o) => Expanded(
          child: _TargetOption(
            option: o,
            selected: o.perDay == value,
            onTap: () => onChanged(o.perDay),
          ),
        );
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(i18n('lainnya.pilih_target_harianmu'),
                    style: HudhudPlay.text(18,
                        weight: FontWeight.w700, height: 24 / 18)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: HudhudPlay.goldSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(i18n('lainnya.langkah_2'),
                    style: HudhudPlay.text(12,
                        weight: FontWeight.w700,
                        color: HudhudPlay.goldInk,
                        letterSpacing: 0.24)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(children: [
            cell(options[0]),
            const SizedBox(width: 8),
            cell(options[1])
          ]),
          const SizedBox(height: 8),
          Row(children: [
            cell(options[2]),
            const SizedBox(width: 8),
            cell(options[3])
          ]),
        ],
      ),
    );
  }
}

class _TargetOption extends StatelessWidget {
  const _TargetOption(
      {required this.option, required this.selected, required this.onTap});

  final DailyTargetOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? HudhudPlay.primaryEdge : HudhudPlay.ink;
    final sub = selected ? HudhudPlay.primaryEdge : HudhudPlay.inkMuted;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? HudhudPlay.primarySoft : HudhudPlay.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudhudPlay.radiusOption),
          side: BorderSide(
              color: selected ? HudhudPlay.primaryEdge : HudhudPlay.outline,
              width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 7, 12, 7),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(option.label,
                          style: HudhudPlay.text(15,
                              weight: FontWeight.w700,
                              color: fg,
                              height: 1.35)),
                      Text(i18n('lainnya.amalan_per_hari', args: {'n': '${option.perDay}'}),
                          style: HudhudPlay.text(13, color: sub, height: 1.4)),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_outline,
                      color: HudhudPlay.primaryEdge, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
