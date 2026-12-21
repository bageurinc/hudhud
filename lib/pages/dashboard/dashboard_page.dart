import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/models/menu_bottom_data.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/home_nav_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/notifikasi_provider.dart';
import 'package:masjid_app/storage/quran_storage.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Status gelembung sholat dan sholat yang ditandai tombol
/// "Tandai Sudah Sholat" (sholat terakhir yang sudah masuk waktunya).
({Map<int, PrayerBubbleState> states, ShalatTimeItem? markTarget})
    resolvePrayerStates(
  List<ShalatTimeItem> items,
  ShalatTimeItem next,
  Duration remaining,
  Set<int> done,
) {
  int minutesOf(String hhmm) {
    final p = hhmm.split(':');
    return (int.tryParse(p.first) ?? 0) * 60 +
        (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  final Set<int> arrived;
  if (next.id > 1) {
    arrived = {
      for (final i in items)
        if (i.id < next.id) i.id
    };
  } else {
    // Berikutnya Subuh: entah sebelum Subuh (belum ada) atau setelah Isya.
    final nowMinutes = minutesOf(next.waktu) - remaining.inMinutes;
    arrived = nowMinutes < 0 ? {for (final i in items) i.id} : <int>{};
  }
  ShalatTimeItem? target;
  for (final i in items) {
    if (arrived.contains(i.id) && !done.contains(i.id)) target = i;
  }
  return (
    states: {
      for (final i in items)
        i.id: done.contains(i.id)
            ? PrayerBubbleState.done
            : (i.id == next.id
                ? PrayerBubbleState.current
                : PrayerBubbleState.pending),
    },
    markTarget: target,
  );
}

String _initials(String name) {
  final parts = name
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty);
  if (parts.isEmpty) return 'HH';
  final letters = parts.length == 1
      ? parts.first.substring(0, parts.first.length.clamp(0, 2))
      : '${parts.first[0]}${parts.elementAt(1)[0]}';
  return letters.toUpperCase();
}

/// Beranda gamified (Stitch "Hudhud - Beranda").
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(locationProvider).hasCoordinates) {
        _initializeLocation();
      }
    });
  }

  Future<void> _initializeLocation() async {
    final message =
        await ref.read(locationProvider.notifier).detect(openSettings: false);
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      HudhudSnackBar(
          content: Text(
              context.t('beranda.location_hint', args: {'message': message}))),
    );
    await _showLocationOptions();
  }

  Future<void> _showLocationOptions() async {
    final choice = await showModalBottomSheet<_LocationChoice>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(context.t('beranda.use_device_location')),
              onTap: () => Navigator.pop(context, _LocationChoice.device),
            ),
            for (final city in _indonesianCities)
              ListTile(
                leading: const Icon(Icons.location_city),
                title: Text(city.name),
                subtitle: Text(city.zoneLabel),
                onTap: () => Navigator.pop(context, city),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == _LocationChoice.device) {
      final message = await ref.read(locationProvider.notifier).detect();
      if (mounted && message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(HudhudSnackBar(content: Text(message)));
      }
      return;
    }
    await ref.read(locationProvider.notifier).setManualLocation(
          name: choice.name,
          latitude: choice.latitude,
          longitude: choice.longitude,
          timeZoneId: choice.timeZoneId,
        );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final location = ref.read(locationProvider);
    if (!location.isDeviceLocation || location.loading) return;
    ref
        .read(locationProvider.notifier)
        .detect(askPermission: false, openSettings: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _goTab(BottomBarEnum tab) =>
      ref.read(homeBottomNavIndexProvider.notifier).state = homeTabIndex(tab);

  @override
  Widget build(BuildContext context) {
    final schedule = ref.watch(jadwalShalatProvider);
    final countdown = ref.watch(prayerCountdownProvider);
    final location = ref.watch(locationProvider);
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final progress = ref.watch(dailyProgressProvider);
    final league = ref.watch(leagueProvider).valueOrNull;
    final unreadNotif = ref.watch(notifikasiUnreadCountProvider);
    final lastRead = QuranStorage().getLastRead();
    final journey = QuranJourney.fromLastRead(
      surah: lastRead['namaSurat'] as String?,
      ayat: lastRead['ayat'] as int?,
      totalAyat: lastRead['totalAyat'] as int?,
    );
    final fullName = (user?.name ?? '').trim();
    final firstName = fullName.isEmpty
        ? context.t('beranda.friend')
        : fullName.split(RegExp(r'\s+')).first;

    final quick = [
      QuickAccessItem(
          context.t('beranda.quick.quran'),
          Icons.menu_book,
          BerandaColors.primaryStrong,
          const Color(0xFF80290E),
          Colors.white,
          () => _goTab(BottomBarEnum.alquran)),
      QuickAccessItem(
          context.t('beranda.quick.kiblat'),
          Icons.explore,
          BerandaColors.secondaryStrong,
          BerandaColors.secondaryEdgeStrong,
          Colors.white,
          () => context.push(AppRoutes.kiblat)),
      QuickAccessItem(
          context.t('beranda.quick.hadits'),
          Icons.auto_stories,
          const Color(0xFFFFC244),
          BerandaColors.tertiaryStrong,
          const Color(0xFF271900),
          () => context.push(AppRoutes.hadits)),
      QuickAccessItem(
          context.t('beranda.quick.doa'),
          Icons.volunteer_activism,
          BerandaColors.primaryContainer,
          const Color(0xFF80290E),
          Colors.white,
          () => context.push(AppRoutes.doa)),
      QuickAccessItem(
          context.t('beranda.quick.dzikir'),
          Icons.spa,
          const Color(0xFF008374),
          BerandaColors.secondaryEdgeStrong,
          Colors.white,
          () => context.push(AppRoutes.dzikir)),
      QuickAccessItem(
          context.t('beranda.quick.tasbih'),
          Icons.touch_app,
          BerandaColors.tertiaryStrong,
          const Color(0xFF271900),
          Colors.white,
          () => context.push(AppRoutes.dzikir)),
      QuickAccessItem(
          context.t('beranda.quick.masjid'),
          Icons.mosque,
          BerandaColors.surfaceHigh,
          HudhudPlay.hint,
          HudhudPlay.ink,
          () => context.push(AppRoutes.cariMasjid)),
    ];

    Widget prayerCard() => schedule.when(
          loading: () => const _PrayerSkeleton(),
          error: (_, __) => PlayCard(
            child: Column(
              children: [
                Text(context.t('beranda.prayer.load_failed'),
                    style: HudhudPlay.text(14, weight: FontWeight.w700)),
                const SizedBox(height: 12),
                PlayButton(
                  label: context.t('beranda.prayer.retry'),
                  uppercase: false,
                  variant: PlayButtonVariant.secondary,
                  onPressed: () => ref.invalidate(jadwalShalatProvider),
                ),
              ],
            ),
          ),
          data: (jadwal) {
            final info = countdown.valueOrNull;
            if (info == null) return const _PrayerSkeleton();
            final items = jadwal.toItems();
            final resolved = resolvePrayerStates(items, info.nextShalat,
                info.timeRemaining, progress.prayersDone);
            return NextPrayerCard(
              items: items,
              next: info.nextShalat,
              remaining: info.timeRemaining,
              states: resolved.states,
              markTarget: resolved.markTarget,
              onMark: () {
                final target = resolved.markTarget;
                if (target == null) return;
                ref.read(dailyProgressProvider.notifier).markPrayer(target.id);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(HudhudSnackBar(
                      content: Text(context.t('beranda.prayer.marked', args: {
                    'prayer': prayerName(target.label),
                    'xp': '$kPrayerXp',
                  }))));
              },
              onInfo: () => ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(HudhudSnackBar(
                    content: Text(context.t('beranda.prayer.next_info', args: {
                  'prayer': prayerName(info.nextShalat.label),
                  'time': info.nextShalat.waktu,
                })))),
            );
          },
        );

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              height: 64,
              color: HudhudPlay.background.withValues(alpha: .95),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: BerandaHeader(
                unreadCount: unreadNotif,
                onNotification: () => context.push(AppRoutes.notifikasi),
              ),
            ),
            Expanded(
              child: HudhudPullToRefresh(
                onRefresh: () async {
                  if (location.isDeviceLocation && !location.loading) {
                    await ref
                        .read(locationProvider.notifier)
                        .detect(askPermission: false, openSettings: false);
                  }
                  ref.read(dailyProgressProvider.notifier).refresh();
                  ref.invalidate(jadwalShalatProvider);
                  ref.invalidate(leagueProvider);
                  await Future.wait([
                    ref
                        .read(jadwalShalatProvider.future)
                        .then<void>((_) {}, onError: (_) {}),
                    ref
                        .read(leagueProvider.future)
                        .then<void>((_) {}, onError: (_) {}),
                  ]);
                },
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    StatBar(
                      streak: progress.streak,
                      gems: progress.gems,
                      hearts: progress.hearts,
                      location: location.name,
                      onLocation:
                          location.loading ? null : _showLocationOptions,
                    ),
                    const SizedBox(height: 16),
                    MascotGreeting(
                        name: firstName, remaining: progress.amalanRemaining),
                    const SizedBox(height: 16),
                    prayerCard(),
                    const SizedBox(height: 16),
                    DailyTargetCard(
                      progress: progress,
                      onToggle: (m) => ref
                          .read(dailyProgressProvider.notifier)
                          .toggleMission(m),
                    ),
                    const SizedBox(height: 16),
                    QuranJourneyCard(
                      journey: journey,
                      level: progress.level,
                      onStart: () => _goTab(BottomBarEnum.alquran),
                    ),
                    const SizedBox(height: 16),
                    QuickAccess(items: quick),
                    const SizedBox(height: 16),
                    LeagueCard(
                      message: league == null
                          ? (progress.totalXp > 0
                              ? context.t('beranda.league.guest_xp',
                                  args: {'xp': '${progress.totalXp}'})
                              : context.t('beranda.league.collect'))
                          : context.t('beranda.league.rank', args: {
                              'rank': '${league.rank}',
                              'tier': league.tierName,
                              'xp': '${league.weeklyXp}',
                            }),
                      initials: [
                        if (league != null)
                          for (final s
                              in league.standings.where((s) => !s.isMe).take(3))
                            s.initials,
                        _initials(fullName.isEmpty ? firstName : fullName),
                      ],
                      onOpen: () => _goTab(BottomBarEnum.liga),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerSkeleton extends StatelessWidget {
  const _PrayerSkeleton();

  @override
  Widget build(BuildContext context) => Skeletonizer(
        enabled: true,
        child: PlayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i18n('lainnya.sholat_berikutnya'),
                  style: HudhudPlay.text(12)),
              const SizedBox(height: 8),
              Text(i18n('lainnya.ashar_15_12'), style: HudhudPlay.text(32)),
              const SizedBox(height: 16),
              const SizedBox(height: 60, width: double.infinity),
              const SizedBox(height: 48, width: double.infinity),
            ],
          ),
        ),
      );
}

class _LocationChoice {
  const _LocationChoice({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.timeZoneId,
    required this.zoneLabel,
  });

  static const device = _LocationChoice(
    name: '',
    latitude: 0,
    longitude: 0,
    timeZoneId: '',
    zoneLabel: '',
  );

  final String name;
  final double latitude;
  final double longitude;
  final String timeZoneId;
  final String zoneLabel;
}

const _indonesianCities = <_LocationChoice>[
  _LocationChoice(
      name: 'Jakarta',
      latitude: -6.2088,
      longitude: 106.8456,
      timeZoneId: 'Asia/Jakarta',
      zoneLabel: 'WIB'),
  _LocationChoice(
      name: 'Makassar',
      latitude: -5.1477,
      longitude: 119.4327,
      timeZoneId: 'Asia/Makassar',
      zoneLabel: 'WITA'),
  _LocationChoice(
      name: 'Kupang',
      latitude: -10.1772,
      longitude: 123.6070,
      timeZoneId: 'Asia/Makassar',
      zoneLabel: 'WITA'),
  _LocationChoice(
      name: 'Jayapura',
      latitude: -2.5916,
      longitude: 140.6690,
      timeZoneId: 'Asia/Jayapura',
      zoneLabel: 'WIT'),
];
