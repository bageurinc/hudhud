import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/tab_header.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/components/language_sheet.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/review/review_prompt.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/user_model.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/pages/onboarding/onboard_page.dart';
import 'package:masjid_app/providers/akun_provider.dart';
import 'package:masjid_app/providers/akun_stats_provider.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/theme_mode_provider.dart';
import 'package:masjid_app/providers/tilawah_provider.dart';
import 'package:masjid_app/components/theme_sheet.dart';
import 'package:masjid_app/pages/quran/new_quran/quran_play_widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Nama hari singkat, Senin = indeks 0.
String _hari(BuildContext context, int i) =>
    context.t('common.weekday_short.${i + 1}');

String _formatThousands(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Tab Akun (Stitch "Hudhud - Akun"): profil, statistik, aktivitas XP
/// pekan ini, undang teman, pengaturan, dan keluar.
class AkunPage extends ConsumerWidget {
  const AkunPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final version = ref.watch(appVersionProvider).valueOrNull ?? '0.0.0';
    final progress = ref.watch(dailyProgressProvider);
    final tilawah = ref.watch(tilawahProvider);
    final stats = ref.watch(akunStatsProvider);
    final now = ref.watch(akunClockProvider)();
    final loggedIn = user != null && !user.isGuest;
    final leagueTier = ref.watch(leagueProvider).valueOrNull?.tierName;

    final name = loggedIn && user.name.trim().isNotEmpty
        ? user.name
        : context.t('akun.guest');
    final handle = loggedIn && user.email.contains('@')
        ? '@${user.email.split('@').first.toLowerCase()}'
        : context.t('akun.not_signed_in');
    final joined = joinedAt(now);
    final subtitle = context.t('akun.joined', args: {
      'handle': handle,
      'date': '${context.t('common.month_short.${joined.month}')} '
          '${joined.year}',
    });

    return ColoredBox(
      color: HudhudPlay.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(onSettings: () => context.push(AppRoutes.pengaturanUmum)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  _ProfileCard(
                    name: name,
                    subtitle: subtitle,
                    photo: user?.photo ?? '',
                    liga: leagueTier == null
                        ? ligaName(progress.totalXp)
                        : context.t('akun.league', args: {'tier': leagueTier}),
                    level: progress.level,
                    loggedIn: loggedIn,
                    onEdit: loggedIn
                        ? () => context.push(AppRoutes.profileEdit)
                        : () => _signIn(ref),
                    onShare: () => _share(context),
                  ),
                  const SizedBox(height: 16),
                  _StatsGrid(
                    streak: progress.streak,
                    totalXp: progress.totalXp,
                    khatam: tilawah.khatamDone,
                    prayerPercent: stats.prayerPercent,
                  ),
                  const SizedBox(height: 16),
                  _WeekChart(stats: stats),
                  const SizedBox(height: 16),
                  _FriendsCard(
                      initials: UserModel.initialsOf(name),
                      onInvite: () => _share(context)),
                  const SizedBox(height: 16),
                  _SettingRow(
                    icon: Icons.notifications_active_outlined,
                    iconColor: HC.primary,
                    title: context.t('akun.settings.adzan'),
                    onTap: () => context.push(AppRoutes.pengaturanAdzan),
                  ),
                  _SettingRow(
                    icon: Icons.location_on_outlined,
                    iconColor: HC.secondary,
                    title: context.t('akun.settings.location'),
                    onTap: () => _showLocationSheet(context, ref),
                  ),
                  _SettingRow(
                    icon: Icons.menu_book_outlined,
                    iconColor: HC.primary,
                    title: context.t('akun.settings.quran'),
                    subtitle: context.t('akun.settings.quran_subtitle'),
                    onTap: () => context.push(AppRoutes.quranPengaturan),
                  ),
                  _SettingRow(
                    icon: Icons.language,
                    iconColor: HC.tertiary,
                    title: context.t('akun.settings.language'),
                    value: currentLanguageName(context),
                    onTap: () => showLanguageSheet(context),
                  ),
                  _SettingRow(
                    icon: themeMode == ThemeMode.dark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    iconColor: HC.primary,
                    title: context.t('akun.settings.theme'),
                    value: themeModeLabel(context, themeMode),
                    valueSmall: true,
                    onTap: () => showThemeSheet(context),
                    trailing: _ThemeSwitch(
                      on: isDark,
                      onTap: () => ref.read(themeModeProvider.notifier).set(
                          isDark ? ThemeMode.light : ThemeMode.dark),
                    ),
                  ),
                  _SettingRow(
                    icon: Icons.track_changes,
                    iconColor: HC.secondary,
                    title: context.t('akun.settings.daily_target'),
                    value: context.t('common.deeds',
                        args: {'count': '${progress.dailyTarget}'}),
                    onTap: () => _showTargetSheet(context, ref),
                  ),
                  _SettingRow(
                    icon: Icons.star_outline_rounded,
                    iconColor: HC.tertiary,
                    title: context.t('akun.settings.rate_app'),
                    subtitle: context.t('akun.settings.rate_app_desc'),
                    onTap: ReviewPrompt.openStore,
                  ),
                  _SettingRow(
                    icon: Icons.info_outline,
                    iconColor: HudhudPlay.inkMuted,
                    title: context.t('akun.settings.about'),
                    subtitle: context
                        .t('akun.settings.version', args: {'version': version}),
                    onTap: () => _showAbout(context, version),
                  ),
                  const SizedBox(height: 8),
                  if (loggedIn)
                    PlayButton(
                      label: context.t('akun.logout.button'),
                      uppercase: false,
                      height: 52,
                      fillColor: HudhudPlay.surface,
                      edgeColor: HC.error,
                      borderColor: HC.error,
                      foregroundColor: HC.error,
                      gap: 8,
                      leading: Icon(Icons.logout, color: HC.error),
                      onPressed: () => _confirmLogout(context, ref),
                    )
                  else
                    PlayButton(
                      label: context.t('akun.sign_in_button'),
                      uppercase: false,
                      height: 52,
                      gap: 8,
                      leading: const Icon(Icons.login, color: Colors.white),
                      onPressed: () => _signIn(ref),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void _share(BuildContext context) =>
      SharePlus.instance.share(ShareParams(text: context.t('akun.share_text')));

  /// Tamu keluar dari sesi tamu dulu; router lalu membuka halaman Masuk.
  static void _signIn(WidgetRef ref) =>
      ref.read(authNotifierProvider.notifier).logout();

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HudhudPlay.surface,
        title: Text(ctx.t('akun.logout.title'), style: hHeadline(18)),
        content: Text(ctx.t('akun.logout.body'), style: hBody(14)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.t('common.cancel'),
                  style: hLabel(14, HudhudPlay.inkMuted))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.t('akun.logout.button'),
                  style: hLabel(14, HC.error))),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(authNotifierProvider.notifier).logout();
  }

  void _showTargetSheet(BuildContext context, WidgetRef ref) {
    final current = ref.read(dailyProgressProvider).dailyTarget;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HudhudPlay.background,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ctx.t('akun.target.title'), style: hHeadline(22)),
                const SizedBox(height: 4),
                Text(ctx.t('akun.target.subtitle'), style: hBody(14)),
                const SizedBox(height: 16),
                for (final o in DailyTargetOption.all) ...[
                  TactileCard(
                    borderColor: o.perDay == current
                        ? HC.primaryContainer
                        : HudhudPlay.outline,
                    color: o.perDay == current ? HC.primaryFixed : Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    onTap: () {
                      PreferencesService.dailyTarget = o.perDay;
                      ref.read(dailyProgressProvider.notifier).refresh();
                      Navigator.pop(ctx);
                    },
                    child: Row(children: [
                      Expanded(
                          child: Text(ctx.t(o.labelKey),
                              style: hLabel(16, HudhudPlay.ink))),
                      Text(
                          ctx.t('common.deeds', args: {'count': '${o.perDay}'}),
                          style: hBody(14)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLocationSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HudhudPlay.background,
      showDragHandle: true,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final loc = ref.watch(locationProvider);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ctx.t('akun.location.title'), style: hHeadline(22)),
                const SizedBox(height: 16),
                PlayCard(
                  radius: 12,
                  child: Column(children: [
                    _InfoLine(
                        icon: Icons.location_on_outlined,
                        label: ctx.t('akun.location.location'),
                        value: loc.name),
                    Divider(height: 24, color: HudhudPlay.outline),
                    _InfoLine(
                        icon: Icons.calculate_outlined,
                        label: ctx.t('akun.location.method'),
                        value: ctx.t('akun.location.method_value')),
                  ]),
                ),
                const SizedBox(height: 16),
                PlayButton(
                  label: ctx.t('akun.location.update'),
                  uppercase: false,
                  loading: loc.loading,
                  gap: 8,
                  leading: const Icon(Icons.my_location, color: Colors.white),
                  onPressed: () async {
                    final err =
                        await ref.read(locationProvider.notifier).detect();
                    if (err != null && ctx.mounted) showIbadahToast(ctx, err);
                  },
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  void _showAbout(BuildContext context, String version) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HudhudPlay.surface,
        title: Text(ctx.t('akun.about.title'), style: hHeadline(18)),
        content: Text(
          ctx.t('akun.about.body', args: {'version': version}),
          style: hBody(14),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              showLicensePage(
                  context: context,
                  applicationName: 'Hudhud',
                  applicationVersion: version);
            },
            child: Text(ctx.t('akun.about.licenses'),
                style: hLabel(14, HudhudPlay.inkMuted)),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  Text(ctx.t('common.close'), style: hLabel(14, HC.primary))),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSettings});
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => HudhudTabHeader(
        icon: Icons.person,
        title: context.t('akun.title'),
        subtitle: context.t('akun.subtitle'),
        tileColor: BerandaColors.tertiaryFixed,
        tileEdge: BerandaColors.tertiaryFixedDim,
        iconColor: BerandaColors.onTertiaryFixed,
        actions: [
          HudhudTabHeader.boxButton(
            icon: Icons.settings_outlined,
            iconColor: HudhudPlay.inkMuted,
            tooltip: context.t('common.settings'),
            onTap: onSettings,
          ),
        ],
      );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.subtitle,
    required this.photo,
    required this.liga,
    required this.level,
    required this.loggedIn,
    required this.onEdit,
    required this.onShare,
  });

  final String name;
  final String subtitle;
  final String photo;
  final String liga;
  final int level;
  final bool loggedIn;
  final VoidCallback onEdit;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
      child: Text(UserModel.initialsOf(name),
          style: HudhudPlay.text(32,
              weight: FontWeight.w800,
              color: HC.onPrimaryFixed,
              height: 38 / 32,
              letterSpacing: -0.64)),
    );
    return PlayCard(
      radius: 12,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: HC.primaryFixed,
                    shape: BoxShape.circle,
                    border: Border.all(color: HC.tertiaryFixedDim, width: 4),
                  ),
                  child: ClipOval(
                    child: photo.isEmpty
                        ? initials
                        : Image.network(photo,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => initials),
                  ),
                ),
                Positioned(
                  top: -12,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: HC.tertiaryFixedDim,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(Icons.workspace_premium,
                        size: 16, color: HC.onTertiaryFixed),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(name,
              textAlign: TextAlign.center,
              style: hHeadline(22).copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(subtitle, textAlign: TextAlign.center, style: hBody(14)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _Badge(
                icon: Icons.emoji_events,
                text: liga,
                bg: HC.tertiaryFixed,
                fg: HC.onTertiaryFixed,
                border: HC.tertiaryFixedDim,
              ),
              _Badge(
                icon: Icons.military_tech,
                text: context.t('akun.level', args: {'level': '$level'}),
                bg: HC.secondaryContainer,
                fg: HC.onSecondaryContainer,
                border: HC.secondaryFixedDim,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(
              child: PlayButton(
                label:
                    context.t(loggedIn ? 'akun.edit_profile' : 'akun.sign_in'),
                uppercase: false,
                height: 48,
                padding: 12,
                gap: 6,
                leading: Icon(loggedIn ? Icons.edit_outlined : Icons.login,
                    size: 18, color: Colors.white),
                onPressed: onEdit,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PlayButton(
                label: context.t('akun.share'),
                uppercase: false,
                variant: PlayButtonVariant.secondary,
                height: 48,
                padding: 12,
                gap: 6,
                leading: Icon(Icons.share, size: 18, color: HudhudPlay.ink),
                onPressed: onShare,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.text,
    required this.bg,
    required this.fg,
    required this.border,
  });

  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border, width: 2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(text, style: hLabel(12, fg)),
        ]),
      );
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.streak,
    required this.totalXp,
    required this.khatam,
    required this.prayerPercent,
  });

  final int streak;
  final int totalXp;
  final int khatam;
  final int prayerPercent;

  @override
  Widget build(BuildContext context) {
    Widget row(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: a),
              const SizedBox(width: 8),
              Expanded(child: b),
            ],
          ),
        );
    return Column(children: [
      row(
        _StatTile(
            icon: Icons.local_fire_department,
            bg: HC.primaryFixed,
            fg: HC.primary,
            value: context
                .t('akun.stats.streak_value', args: {'count': '$streak'}),
            label: context.t('akun.stats.streak')),
        _StatTile(
            icon: Icons.diamond,
            bg: HC.tertiaryFixed,
            fg: HC.tertiary,
            value: _formatThousands(totalXp),
            label: context.t('akun.stats.total_xp')),
      ),
      const SizedBox(height: 8),
      row(
        _StatTile(
            icon: Icons.menu_book,
            bg: HC.secondaryContainer,
            fg: HC.secondary,
            value: context
                .t('akun.stats.khatam_value', args: {'count': '$khatam'}),
            label: context.t('akun.stats.quran')),
        _StatTile(
            icon: Icons.schedule,
            bg: HC.secondaryContainer,
            fg: HC.secondary,
            value: '$prayerPercent%',
            label: context.t('akun.stats.prayer')),
      ),
    ]);
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border(
            top: BorderSide(color: HudhudPlay.outline, width: 2),
            left: BorderSide(color: HudhudPlay.outline, width: 2),
            right: BorderSide(color: HudhudPlay.outline, width: 2),
            bottom: BorderSide(color: HudhudPlay.outline, width: 4),
          ),
        ),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: fg, size: 24),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(value, style: hHeadline(18)),
                Text(label, style: hBody(12)),
              ],
            ),
          ),
        ]),
      );
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.stats});
  final AkunStats stats;

  @override
  Widget build(BuildContext context) {
    final maxXp = stats.weekXp.fold<int>(0, (a, b) => a > b ? a : b);
    return PlayCard(
      radius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child:
                    Text(context.t('akun.week.title'), style: hHeadline(18))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: HC.primaryFixed,
                  borderRadius: BorderRadius.circular(999)),
              child: Text(
                  i18n('lainnya.xp', args: {
                    'weekTotal': '${_formatThousands(stats.weekTotal)}'
                  }),
                  style: hLabel(12, HC.primary)),
            ),
          ]),
          const SizedBox(height: 16),
          Semantics(
            label: context.t('akun.week.semantics', args: {
              'values': [
                for (var i = 0; i < 7; i++)
                  '${_hari(context, i)} ${stats.weekXp[i]}'
              ].join(', ')
            }),
            excludeSemantics: true,
            child: SizedBox(
              height: 128,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(child: _bar(context, i, maxXp)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, int i, int maxXp) {
    const minH = 24.0, maxH = 96.0;
    final xp = stats.weekXp[i];
    final today = i == stats.todayIndex;
    final h = xp <= 0 || maxXp <= 0 ? minH : minH + (maxH - minH) * xp / maxXp;
    final color = today
        ? HC.tertiaryFixedDim
        : (xp > 0 ? HC.primaryContainer : QuranColors.surfaceHighest);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          height: h,
          constraints: const BoxConstraints(maxWidth: 28),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          ),
        ),
        const SizedBox(height: 6),
        Text(_hari(context, i),
            style: hLabel(12, today ? HC.tertiary : HudhudPlay.inkMuted)),
      ],
    );
  }
}

class _FriendsCard extends StatelessWidget {
  const _FriendsCard({required this.initials, required this.onInvite});
  final String initials;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    Widget avatar(Widget child, Color bg) => Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: child,
        );
    return PlayCard(
      radius: 12,
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('akun.friends.title'), style: hHeadline(18)),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                width: 92,
                child: Stack(children: [
                  avatar(Text(initials, style: hLabel(12, HC.onPrimaryFixed)),
                      HC.primaryFixed),
                  Positioned(
                    left: 28,
                    child: avatar(
                        Icon(Icons.person_add_alt_1,
                            size: 16, color: HC.onSecondaryContainer),
                        HC.secondaryContainer),
                  ),
                  Positioned(
                    left: 56,
                    child: avatar(
                        Icon(Icons.person_add_alt_1,
                            size: 16, color: HC.onTertiaryFixed),
                        HC.tertiaryFixed),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              Text(context.t('akun.friends.subtitle'), style: hBody(14)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        PlayButton(
            label: context.t('akun.friends.invite'),
            height: 48,
            padding: 24,
            onPressed: onInvite),
      ]),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.value,
    this.valueSmall = false,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String? value;
  final bool valueSmall;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: HudhudPlay.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: HudhudPlay.outline, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(icon, color: iconColor, size: 24),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: hLabel(14, HudhudPlay.ink)),
                      if (subtitle != null) Text(subtitle!, style: hBody(12)),
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 100),
                    child: Text(value!,
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: hBody(valueSmall ? 12 : 14)),
                  ),
                ],
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ] else ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: HudhudPlay.inkMuted),
                ],
              ]),
            ),
          ),
        ),
      );
}

/// Sakelar cepat Terang ↔ Gelap. Pilihan "Ikuti sistem" ada di lembar tema.
class _ThemeSwitch extends StatelessWidget {
  const _ThemeSwitch({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        button: true,
        label: context.t('akun.settings.theme_dark'),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 48,
            height: 28,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: on ? HC.primaryContainer : QuranColors.surfaceHighest,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: on ? HudhudPlay.primaryEdge : HudhudPlay.outline,
                  width: 2),
            ),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                  color: on ? Colors.white : HC.primaryContainer,
                  shape: BoxShape.circle),
            ),
          ),
        ),
      );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: HC.secondary, size: 22),
        const SizedBox(width: 12),
        Text(label, style: hBody(14)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: hLabel(14, HudhudPlay.ink)),
        ),
      ]);
}
