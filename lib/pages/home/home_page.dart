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
      body: CustomMultiChildLayout(
        delegate: _HomeShellLayout(overhang: HudhudBottomNav.overhang),
        children: [
          LayoutId(
            id: _HomeShellLayout.bodyId,
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: IndexedStack(index: selected, children: _pages),
            ),
          ),
          LayoutId(
            id: _HomeShellLayout.navId,
            child: HudhudBottomNav(
              selected: selected,
              includeOverhangSpace: true,
              onSelect: (index) {
                if (index == selected) return;
                HapticFeedback.selectionClick();
                ref.read(homeBottomNavIndexProvider.notifier).state = index;
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeShellLayout extends MultiChildLayoutDelegate {
  _HomeShellLayout({required this.overhang});

  final double overhang;

  static const bodyId = 'body';
  static const navId = 'nav';

  @override
  void performLayout(Size size) {
    final navSize = layoutChild(
      navId,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: 0,
        maxHeight: size.height,
      ),
    );
    final barHeight = (navSize.height - overhang).clamp(0.0, size.height);
    layoutChild(
      bodyId,
      BoxConstraints.tightFor(
        width: size.width,
        height: (size.height - barHeight).clamp(0.0, size.height),
      ),
    );
    positionChild(bodyId, Offset.zero);
    positionChild(navId, Offset(0, size.height - navSize.height));
  }

  @override
  bool shouldRelayout(_HomeShellLayout oldDelegate) =>
      oldDelegate.overhang != overhang;
}

/// Navigasi utama lima tab (desain Stitch Hudhud dengan tombol Ibadah
/// terangkat di tengah).
class HudhudBottomNav extends StatelessWidget {
  const HudhudBottomNav({
    super.key,
    required this.selected,
    required this.onSelect,
    this.ligaBadge = true,
    this.includeOverhangSpace = false,
  });

  /// Ruang transparan di atas garis tepi agar bagian tombol tengah yang
  /// menonjol tetap bisa disentuh penuh di dalam batas render box.
  static const double overhang = 12;

  final int selected;
  final ValueChanged<int> onSelect;
  final bool ligaBadge;
  final bool includeOverhangSpace;

  static const _items = [
    ('home', 'nav.home'),
    ('quran', 'nav.quran'),
    ('ibadah', 'nav.ibadah'),
    ('liga', 'nav.league'),
    ('account', 'nav.account'),
  ];

  @override
  Widget build(BuildContext context) {
    final topPad = includeOverhangSpace ? overhang : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: topPad,
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: HudhudPlay.surface,
              border: Border(
                top: BorderSide(color: HudhudPlay.outline, width: 2),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F1C1C19),
                  blurRadius: 20,
                  offset: Offset(0, -6),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, item) in _items.indexed)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: i == 2 && includeOverhangSpace
                                ? (topPad - 10).clamp(0.0, double.infinity)
                                : topPad + 10,
                            bottom: 8,
                          ),
                          child: _NavItem(
                            asset: item.$1,
                            label: context.t(item.$2),
                            active: i == selected,
                            featured: i == 2,
                            raisedInFlow: i == 2 && includeOverhangSpace,
                            badge: ligaBadge && i == 3,
                            onTap: () => onSelect(i),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.asset,
    required this.label,
    required this.active,
    required this.featured,
    required this.raisedInFlow,
    required this.badge,
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool active;
  final bool featured;
  final bool raisedInFlow;
  final bool badge;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  static const _activeShadowColor = Color(0xFF80290E);
  static const _featuredBorderColor = Color(0xFF005046);
  static const _featuredGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF008374), Color(0xFF00685B)],
  );
  static const _featuredShadow = BoxShadow(
    color: Color(0x4200685B),
    blurRadius: 14,
    offset: Offset(0, 6),
  );
  static const _dotShadow = BoxShadow(
    color: Color(0x1A000000),
    blurRadius: 2,
    offset: Offset(0, 1),
  );

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  Widget _buildFeaturedIcon() {
    final ringColor = HudhudPlay.background;
    final button = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
          decoration: BoxDecoration(
            color: _featuredBorderColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              _featuredShadow,
              BoxShadow(color: ringColor, spreadRadius: 4),
            ],
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: _featuredGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SvgPicture.string(
              navIcons[widget.asset]!,
              width: 36,
              height: 36,
            ),
          ),
        ),
        Positioned(
          top: -4,
          right: -4,
          child: Container(
            width: 14,
            height: 14,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFFC244),
              shape: BoxShape.circle,
              border: Border.all(color: HudhudPlay.surface, width: 2),
              boxShadow: const [_dotShadow],
            ),
            child: Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Color(0xFF7B5800),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ],
    );

    if (widget.raisedInFlow) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: button,
      );
    }

    return SizedBox(
      width: 56,
      height: 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            bottom: 4,
            left: 0,
            right: 0,
            height: 56,
            child: button,
          ),
        ],
      ),
    );
  }

  Widget _buildStandardIcon() {
    final activeColor = BerandaColors.primary;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 48,
          height: 44,
          alignment: Alignment.center,
          decoration: widget.active
              ? BoxDecoration(
                  color: BerandaColors.primaryFixed.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: activeColor, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: _activeShadowColor,
                      offset: Offset(0, 2),
                    ),
                  ],
                )
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                ),
          child: SvgPicture.string(
            navIcons[widget.asset]!,
            width: 32,
            height: 32,
          ),
        ),
        if (widget.badge)
          Positioned(
            top: 2,
            right: 4,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
                border: Border.all(color: HudhudPlay.surface, width: 2),
                boxShadow: const [_dotShadow],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = HudhudPlay.dark;
    final labelColor = widget.featured
        ? (dark ? BerandaColors.secondary : const Color(0xFF00685B))
        : widget.active
            ? BerandaColors.primary
            : HudhudPlay.inkMuted;

    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1.0,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              widget.featured ? _buildFeaturedIcon() : _buildStandardIcon(),
              SizedBox(height: widget.raisedInFlow ? 8 : 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontFamily: HudhudPlay.font,
                    fontSize: 11,
                    fontWeight: widget.active || widget.featured
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: labelColor,
                    height: 1,
                    letterSpacing: -0.25,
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
