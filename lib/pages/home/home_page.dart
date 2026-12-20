import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/akun/akun_page.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/dashboard/dashboard_page.dart';
import 'package:masjid_app/pages/ibadah/ibadah_page.dart';
import 'package:masjid_app/pages/home/nav_icons.dart';
import 'package:masjid_app/pages/liga/liga_page.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/providers/home_nav_provider.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const _pages = [
    DashboardPage(),
    AlquranPage(),
    IbadahPage(),
    LigaPage(),
    AkunPage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sinkron XP/streak/Liga ke server selama shell utama terbuka.
    ref.watch(progressSyncProvider);
    final selected =
        ref.watch(homeBottomNavIndexProvider).clamp(0, _pages.length - 1);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: IndexedStack(index: selected, children: _pages),
      bottomNavigationBar: HudhudBottomNav(
        selected: selected,
        onSelect: (index) {
          if (index == selected) return;
          HapticFeedback.selectionClick();
          ref.read(homeBottomNavIndexProvider.notifier).state = index;
        },
      ),
    );
  }
}

/// Navigasi utama lima tab.
class HudhudBottomNav extends StatelessWidget {
  const HudhudBottomNav(
      {super.key,
      required this.selected,
      required this.onSelect,
      this.ligaBadge = true});

  final int selected;
  final ValueChanged<int> onSelect;
  final bool ligaBadge;

  static const _items = [
    ('home', 'nav.home'),
    ('quran', 'nav.quran'),
    ('ibadah', 'nav.ibadah'),
    ('liga', 'nav.league'),
    ('account', 'nav.account'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          border: Border(
              top: BorderSide(
                  color: HudhudPlay.dark
                      ? HudhudPlay.outline
                      : const Color(0xFFE8DFD5),
                  width: 2)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0F1C1C19), blurRadius: 20, offset: Offset(0, -6))
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, item) in _items.indexed)
                  Expanded(
                      child: _NavItem(
                    asset: item.$1,
                    label: context.t(item.$2),
                    active: i == selected,
                    featured: i == 2,
                    badge: ligaBadge && i == 3,
                    onTap: () => onSelect(i),
                  )),
              ],
            ),
          ),
        ),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.asset,
      required this.label,
      required this.active,
      required this.featured,
      required this.badge,
      required this.onTap});

  final String asset;
  final String label;
  final bool active;
  final bool featured;
  final bool badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = HudhudPlay.dark;
    final color = featured
        ? (dark ? BerandaColors.secondary : const Color(0xFF00685B))
        : active
            ? (dark ? BerandaColors.primary : const Color(0xFFB84A27))
            : HudhudPlay.inkMuted;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: featured ? 56 : 48,
                height: featured ? 56 : 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: featured
                      ? null
                      : active
                          ? (dark
                              ? BerandaColors.primaryFixed
                              : const Color(0xFFFDF0EB))
                          : null,
                  gradient: featured
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF14B8A6), Color(0xFF008374)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  border: featured
                      ? Border.all(color: const Color(0xFF00685B), width: 2)
                      : active
                          ? Border.all(color: const Color(0xFFE0704F), width: 2)
                          : null,
                  boxShadow: featured
                      ? const [
                          BoxShadow(
                            color: Color(0x4700685B),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          )
                        ]
                      : active
                          ? const [
                              BoxShadow(
                                color: Color(0xFFE0704F),
                                offset: Offset(0, 2),
                              )
                            ]
                          : null,
                ),
                child: SvgPicture.string(navIcons[asset]!,
                    width: featured ? 36 : 32, height: featured ? 36 : 32),
              ),
              if (featured)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFC244),
                        shape: BoxShape.circle,
                        border: Border.all(color: HudhudPlay.surface, width: 2),
                      )),
                ),
              if (badge)
                Positioned(
                  top: 1,
                  right: 2,
                  child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                        border: Border.all(color: HudhudPlay.surface, width: 2),
                      )),
                ),
            ]),
            const SizedBox(height: 4),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                      fontFamily: 'NunitoSans',
                      fontSize: 11,
                      fontWeight: active || featured
                          ? FontWeight.w800
                          : FontWeight.w700,
                      color: color,
                      height: 1),
                )),
          ]),
        ),
      ),
    );
  }
}
