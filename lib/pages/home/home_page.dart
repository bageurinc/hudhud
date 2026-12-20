import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/akun/akun_page.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/dashboard/dashboard_page.dart';
import 'package:masjid_app/pages/ibadah/ibadah_page.dart';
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

/// Navigasi bawah 5 tab (Stitch "Hudhud - Beranda").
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
    (Icons.home_outlined, 'nav.home'),
    (Icons.menu_book_outlined, 'nav.quran'),
    (Icons.mosque_outlined, 'nav.ibadah'),
    (Icons.emoji_events_outlined, 'nav.league'),
    (Icons.person_outline, 'nav.account'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Color(0x0F201A18), blurRadius: 16, offset: Offset(0, -4))
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final (i, item) in _items.indexed)
                  _NavItem(
                    icon: item.$1,
                    label: context.t(item.$2),
                    active: i == selected,
                    badge: ligaBadge && i == 3,
                    onTap: () => onSelect(i),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? BerandaColors.onPrimaryFixed : HudhudPlay.inkMuted;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? BerandaColors.primaryFixed : null,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 22, color: color),
                  Text(label,
                      style: HudhudPlay.text(12,
                          weight: FontWeight.w700,
                          color: color,
                          height: 16 / 12,
                          letterSpacing: 0.24)),
                ],
              ),
              if (badge)
                const Positioned(
                  top: 0,
                  right: 0,
                  child: SizedBox(
                    width: 8,
                    height: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: BerandaColors.error, shape: BoxShape.circle),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
