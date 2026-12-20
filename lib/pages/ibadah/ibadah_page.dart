import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/models/doa_harian_data.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/pages/kiblat/kiblat_math.dart';
import 'package:masjid_app/pages/tasbih/tasbih_store.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/home_nav_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/nearby_masjid_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _hariPendek = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu'
];
const _bulanPendek = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des'
];
const _bulanHijriah = [
  'Muharram',
  'Safar',
  'Rabiul Awal',
  'Rabiul Akhir',
  'Jumadil Awal',
  'Jumadil Akhir',
  'Rajab',
  "Sya'ban",
  'Ramadhan',
  'Syawal',
  "Dzulqa'dah",
  'Dzulhijjah'
];

/// "Sabtu, 20 Des 2026 • 29 Jumadil Akhir 1448 H"
String ibadahDateLabel(DateTime d) {
  final h = HijriCalendar.fromDate(d);
  return '${_hariPendek[d.weekday - 1]}, ${d.day} ${_bulanPendek[d.month - 1]} ${d.year}'
      ' • ${h.hDay} ${_bulanHijriah[h.hMonth - 1]} ${h.hYear} H';
}

/// Label zona waktu, mis. "WIB (UTC+7)".
String zoneLabel(String zoneId) {
  tzdata.initializeTimeZones();
  int offsetH;
  try {
    offsetH = tz.TZDateTime.now(tz.getLocation(zoneId)).timeZoneOffset.inHours;
  } catch (_) {
    offsetH = 7;
  }
  final utc = 'UTC${offsetH >= 0 ? '+' : ''}$offsetH';
  return switch (zoneId) {
    'Asia/Jakarta' || 'Asia/Pontianak' => 'WIB ($utc)',
    'Asia/Makassar' => 'WITA ($utc)',
    'Asia/Jayapura' => 'WIT ($utc)',
    _ => utc,
  };
}

/// "1j 24m lagi"
String shortRemaining(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h > 0) return '${h}j ${m}m lagi';
  if (m > 0) return '${m}m lagi';
  return '<1m lagi';
}

/// Baris jadwal (7 waktu) di kartu Jadwal Sholat.
class _Slot {
  const _Slot(this.label, this.time, this.icon, {this.prayerId, this.adzanKey});
  final String label;
  final String time;
  final IconData icon;
  final int? prayerId;
  final String? adzanKey;
}

List<_Slot> _slots(JadwalShalatModel j) => [
      _Slot('Imsak', j.imsak, Icons.nights_stay_outlined),
      _Slot('Subuh', j.subuh, Icons.wb_twilight,
          prayerId: 1, adzanKey: AdzanPrayer.subuh),
      _Slot('Terbit', j.terbit, Icons.wb_sunny_outlined),
      _Slot('Dzuhur', j.dzuhur, Icons.light_mode_outlined,
          prayerId: 2, adzanKey: AdzanPrayer.dzuhur),
      _Slot('Ashar', j.ashar, Icons.wb_twilight,
          prayerId: 3, adzanKey: AdzanPrayer.ashar),
      _Slot('Maghrib', j.maghrib, Icons.bedtime_outlined,
          prayerId: 4, adzanKey: AdzanPrayer.maghrib),
      _Slot('Isya', j.isya, Icons.dark_mode_outlined,
          prayerId: 5, adzanKey: AdzanPrayer.isya),
    ];

int _minutes(String hhmm) {
  final p = hhmm.split(':');
  if (p.length != 2) return 0;
  return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
}

/// Tab Ibadah (Stitch "Hudhud - Ibadah").
class IbadahPage extends ConsumerStatefulWidget {
  const IbadahPage({super.key, this.clock});

  /// Untuk tes/screenshot.
  final DateTime Function()? clock;

  @override
  ConsumerState<IbadahPage> createState() => _IbadahPageState();
}

class _IbadahPageState extends ConsumerState<IbadahPage> {
  int _dayOffset = 0;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(dailyProgressProvider);
    final location = ref.watch(locationProvider);
    final zoneId = location.timeZoneId ?? kDefaultTimeZoneId;
    final today = _now;
    final viewDate = today.add(Duration(days: _dayOffset));
    final todayJadwal = ref.watch(jadwalShalatProvider).valueOrNull;
    JadwalShalatModel? jadwal = todayJadwal;
    if (_dayOffset != 0 || jadwal == null) {
      try {
        jadwal = calculatePrayerTimes(
          latitude: location.latitude ?? kDefaultLatitude,
          longitude: location.longitude ?? kDefaultLongitude,
          date: viewDate,
          timeZoneId: zoneId,
        );
      } catch (_) {}
    }
    final next = ref.watch(prayerCountdownProvider).valueOrNull;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  IbadahStatBar(
                    streak: progress.streak,
                    gems: progress.gems,
                    hearts: progress.hearts,
                    location: location.name,
                    onLocation: location.loading ? null : _detectLocation,
                  ),
                  const SizedBox(height: 16),
                  _dateSwitcher(viewDate),
                  const SizedBox(height: 16),
                  if (jadwal != null)
                    _scheduleCard(context, jadwal, zoneId,
                        isToday: _dayOffset == 0,
                        next: _dayOffset == 0 ? next : null,
                        progress: progress),
                  const SizedBox(height: 16),
                  _streakCard(today, progress),
                  const SizedBox(height: 16),
                  _locationTiles(context, location),
                  const SizedBox(height: 16),
                  _dzikirSection(context, progress, todayJadwal),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _detectLocation() async {
    final error = await ref.read(locationProvider.notifier).detect();
    if (error != null && mounted) showIbadahToast(context, error);
  }

  // -------------------------------------------------------------------------

  Widget _header(BuildContext context) => Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: const BoxDecoration(
          color: HudhudPlay.background,
          boxShadow: [
            BoxShadow(
                color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.mosque, size: 26, color: HC.primary),
            const SizedBox(width: 8),
            Text('Ibadah', style: hHeadline(28)),
            const Spacer(),
            Semantics(
              button: true,
              label: 'Jadwal imsakiah & kalender',
              child: GestureDetector(
                onTap: () => context.push(AppRoutes.jadwalImsakiah),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: HudhudPlay.outline, width: 2),
                    boxShadow: const [
                      BoxShadow(color: HudhudPlay.outline, offset: Offset(0, 2))
                    ],
                  ),
                  child: const Icon(Icons.calendar_month_outlined,
                      size: 20, color: HudhudPlay.inkMuted),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _roundNav(IconData icon, String label, VoidCallback? onTap) =>
      Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? 0.4 : 1,
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                  color: HC.surfaceContainer, shape: BoxShape.circle),
              child: Icon(icon, size: 20, color: HudhudPlay.inkMuted),
            ),
          ),
        ),
      );

  Widget _dateSwitcher(DateTime viewDate) => PlayCard(
        radius: 12,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            _roundNav(Icons.chevron_left, 'Hari sebelumnya',
                _dayOffset > -30 ? () => setState(() => _dayOffset--) : null),
            Expanded(
              child: GestureDetector(
                onTap: _dayOffset == 0
                    ? null
                    : () => setState(() => _dayOffset = 0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(ibadahDateLabel(viewDate),
                      textAlign: TextAlign.center,
                      style: hLabel(14, HudhudPlay.ink)),
                ),
              ),
            ),
            _roundNav(Icons.chevron_right, 'Hari berikutnya',
                _dayOffset < 30 ? () => setState(() => _dayOffset++) : null),
          ],
        ),
      );

  // -------------------------------------------------------------------------
  // Jadwal Sholat

  Widget _scheduleCard(
    BuildContext context,
    JadwalShalatModel jadwal,
    String zoneId, {
    required bool isToday,
    required NextShalatInfo? next,
    required DailyProgress progress,
  }) {
    final settings = ref.watch(appSettingsProvider);
    final nextId = next?.nextShalat.id;
    final nowMin = _now.hour * 60 + _now.minute;
    return PlayCard(
      radius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Jadwal Sholat', style: hHeadline(18))),
              Semantics(
                button: true,
                label: 'Pengaturan adzan',
                child: GestureDetector(
                  onTap: () => context.push(AppRoutes.pengaturanAdzan),
                  child: Row(
                    children: [
                      Text(zoneLabel(zoneId),
                          style: hLabel(12, HudhudPlay.inkMuted)),
                      const SizedBox(width: 4),
                      const Icon(Icons.tune,
                          size: 16, color: HudhudPlay.inkMuted),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (next != null) ...[
            _nextHighlight(next),
            const SizedBox(height: 16),
          ],
          for (final s in _slots(jadwal)) ...[
            _slotRow(
              context,
              s,
              done: isToday &&
                  s.prayerId != null &&
                  progress.isPrayerDone(s.prayerId!),
              isNext: isToday && s.prayerId != null && s.prayerId == nextId,
              passed: !isToday ? _dayOffset < 0 : _minutes(s.time) <= nowMin,
              isToday: isToday,
              bellOn: s.adzanKey != null &&
                  settings.adzanEnabled &&
                  settings.isPrayerOn(s.adzanKey!),
            ),
            if (s.label != 'Isya') const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _nextHighlight(NextShalatInfo next) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HC.primaryFixed,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: HC.primaryFixedDim, width: 2),
        ),
        child: Row(
          children: [
            const Raised(
              size: 44,
              fill: HC.primaryContainer,
              edge: HC.primary,
              child: Icon(Icons.wb_twilight, size: 22, color: Colors.white),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sholat Berikutnya',
                      style: hLabel(12, HC.onPrimaryFixedVariant)),
                  // Jam sholat tidak boleh terpotong di layar sempit.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                        '${next.nextShalat.label} ${next.nextShalat.waktu}',
                        style: hHeadline(22, color: HC.onPrimaryFixed)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            HPill(
              text: shortRemaining(next.timeRemaining),
              icon: Icons.schedule,
              bg: HC.tertiaryFixedDim,
              fg: HC.onTertiaryFixed,
              bottomEdge: HC.tertiary,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
          ],
        ),
      );

  Widget _slotRow(
    BuildContext context,
    _Slot s, {
    required bool done,
    required bool isNext,
    required bool passed,
    required bool isToday,
    required bool bellOn,
  }) {
    final Color bg;
    final Color border;
    final double borderW;
    final Color iconColor;
    final Color timeColor;
    if (done) {
      bg = HC.secondaryContainer.withValues(alpha: 0.3);
      border = HC.secondaryFixedDim;
      borderW = 1;
      iconColor = HC.secondary;
      timeColor = HC.secondary;
    } else if (isNext) {
      bg = HC.primaryFixed;
      border = HC.primaryContainer;
      borderW = 2;
      iconColor = HC.primary;
      timeColor = HC.onPrimaryFixedVariant;
    } else {
      bg = HC.surfaceLow;
      border = HudhudPlay.outline;
      borderW = 1;
      iconColor = s.label == 'Terbit' ? HC.tertiary : HudhudPlay.inkMuted;
      timeColor = HudhudPlay.inkMuted;
    }
    final bellColor = !bellOn
        ? HudhudPlay.inkMuted
        : done
            ? HC.secondary
            : isNext
                ? HC.primary
                : HudhudPlay.inkMuted;

    return Container(
      padding: EdgeInsets.all(8 - (borderW - 1)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: borderW),
      ),
      child: Row(
        children: [
          Icon(s.icon, size: 22, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(s.label,
                        style: hLabel(
                            14, isNext ? HC.onPrimaryFixed : HudhudPlay.ink)),
                    if (isNext) ...[
                      const SizedBox(width: 4),
                      const HPill(
                          text: 'Berikutnya',
                          bg: HC.primaryContainer,
                          fg: Colors.white),
                    ],
                  ],
                ),
                Text(s.time,
                    style: HudhudPlay.text(12,
                        weight: (done || isNext)
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: timeColor,
                        height: 16 / 12)),
              ],
            ),
          ),
          SizedBox(
            width: 32,
            height: 32,
            child: s.adzanKey == null
                ? const Icon(Icons.notifications_off_outlined,
                    size: 20, color: HudhudPlay.inkMuted)
                : IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: bellOn
                        ? 'Matikan adzan ${s.label}'
                        : 'Nyalakan adzan ${s.label}',
                    onPressed: () => _toggleBell(s, !bellOn),
                    icon: Icon(
                        bellOn
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        size: 20,
                        color: bellColor),
                  ),
          ),
          const SizedBox(width: 8),
          if (s.prayerId == null)
            const SizedBox(width: 28)
          else
            _checkBox(s,
                done: done, isNext: isNext, passed: passed, isToday: isToday),
        ],
      ),
    );
  }

  Widget _checkBox(_Slot s,
      {required bool done,
      required bool isNext,
      required bool passed,
      required bool isToday}) {
    return Semantics(
      checked: done,
      label: 'Tandai ${s.label}',
      child: GestureDetector(
        onTap: () {
          if (!isToday) {
            showIbadahToast(context, 'Tandai sholat hanya untuk hari ini.');
            return;
          }
          final notifier = ref.read(dailyProgressProvider.notifier);
          if (done) {
            notifier.unmarkPrayer(s.prayerId!);
            return;
          }
          if (!passed) {
            showIbadahToast(
                context, 'Waktu ${s.label} belum masuk (${s.time}).');
            return;
          }
          HapticFeedback.mediumImpact();
          notifier.markPrayer(s.prayerId!);
          showIbadahToast(context, '${s.label} ditandai. +$kPrayerXp XP');
        },
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: done ? HC.secondary : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: done
                    ? HC.secondary
                    : isNext
                        ? HC.primary
                        : HudhudPlay.outline,
                width: 2),
          ),
          child: done
              ? const Icon(Icons.check, size: 18, color: Colors.white)
              : null,
        ),
      ),
    );
  }

  Future<void> _toggleBell(_Slot s, bool on) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    if (on && !ref.read(appSettingsProvider).adzanEnabled) {
      await notifier.setAdzanEnabled(true);
    }
    await notifier.setPrayer(s.adzanKey!, on);
    await resyncAdzan(ref);
    if (mounted) {
      showIbadahToast(context,
          on ? 'Adzan ${s.label} dinyalakan' : 'Adzan ${s.label} dimatikan');
    }
  }

  // -------------------------------------------------------------------------
  // Streak Sholat

  Widget _streakCard(DateTime today, DailyProgress progress) {
    final streak = prayerStreak(today, todayDone: progress.prayersDone);
    // Minggu..Sabtu minggu ini.
    final sunday = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: today.weekday % 7));
    const letters = ['M', 'S', 'S', 'R', 'K', 'J', 'S'];
    const all = {1, 2, 3, 4, 5};
    return PlayCard(
      radius: 12,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Streak Sholat', style: hHeadline(18))),
              HPill(
                text: '$streak Hari',
                bg: HC.tertiaryFixed,
                fg: HC.onTertiaryFixed,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                Builder(builder: (context) {
                  final day = sunday.add(Duration(days: i));
                  final isToday = dayKey(day) == dayKey(today);
                  final lit = isToday
                      ? progress.prayersDone.containsAll(all)
                      : !day.isAfter(today) &&
                          prayersDoneOn(day).containsAll(all);
                  return Column(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color:
                              lit ? HC.tertiaryFixedDim : HC.surfaceContainer,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: lit ? HC.tertiary : HudhudPlay.outline,
                              width: 2),
                        ),
                        child: Icon(
                            lit
                                ? Icons.local_fire_department
                                : Icons.local_fire_department_outlined,
                            size: 18,
                            color: lit ? HC.onTertiaryFixed : HudhudPlay.hint),
                      ),
                      const SizedBox(height: 4),
                      Text(letters[i],
                          style: hLabel(
                              12, isToday ? HC.primary : HudhudPlay.inkMuted)),
                    ],
                  );
                }),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            streak > 0
                ? '$streak hari sholat lengkap berturut-turut!'
                : 'Lengkapi 5 sholat hari ini untuk memulai streak!',
            textAlign: TextAlign.center,
            style: hBody(14),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Kiblat & Masjid

  Widget _locationTiles(BuildContext context, SavedLocation location) {
    final bearing = qiblaBearing(location.latitude ?? kDefaultLatitude,
        location.longitude ?? kDefaultLongitude);
    // Cari masjid hanya saat tab Ibadah terbuka, supaya tidak memanggil
    // layanan peta setiap aplikasi dibuka.
    final tabOpen = ref.watch(homeBottomNavIndexProvider) == 2;
    final masjids = tabOpen ? ref.watch(nearbyMasjidsProvider) : null;
    final masjidSub = masjids == null
        ? 'Cari di sekitarmu'
        : masjids.when(
            data: (list) {
              final near = list.where((m) => m.distanceInMeters < 1000).length;
              if (near > 0) return '$near masjid < 1 km';
              if (list.isNotEmpty) return '${list.length} masjid < 3 km';
              return 'Cari di sekitarmu';
            },
            loading: () => 'Mencari…',
            error: (_, __) => 'Cari di sekitarmu',
          );

    Widget tile({
      required Widget badge,
      required String title,
      required String sub,
      required VoidCallback onTap,
    }) =>
        Expanded(
          child: TactileCard(
            onTap: onTap,
            semanticLabel: title,
            child: SizedBox(
              height: 136,
              child: Column(
                children: [
                  badge,
                  const SizedBox(height: 8),
                  Text(title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: hHeadline(18)),
                  Text(sub,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hBody(12)),
                ],
              ),
            ),
          ),
        );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile(
            badge: SizedBox(
              width: 56,
              height: 62,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: HC.primaryFixed,
                      shape: BoxShape.circle,
                      border: Border.all(color: HC.primaryFixedDim, width: 2),
                    ),
                    child: const Icon(Icons.explore_outlined,
                        size: 30, color: HC.primary),
                  ),
                  Positioned(
                    bottom: -2,
                    child: HPill(
                        text: '${bearing.round()}°',
                        bg: HC.primaryContainer,
                        fg: Colors.white),
                  ),
                ],
              ),
            ),
            title: 'Kiblat',
            sub: "Arah Ka'bah",
            onTap: () => context.push(AppRoutes.kiblat),
          ),
          const SizedBox(width: 16),
          tile(
            badge: Container(
              width: 56,
              height: 56,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: HC.secondaryContainer,
                shape: BoxShape.circle,
                border: Border.all(color: HC.secondaryFixedDim, width: 2),
              ),
              child: const Icon(Icons.pin_drop_outlined,
                  size: 30, color: HC.secondary),
            ),
            title: 'Masjid Terdekat',
            sub: masjidSub,
            onTap: () => context.push(AppRoutes.cariMasjid),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Dzikir & Doa

  Widget _dzikirSection(
      BuildContext context, DailyProgress progress, JadwalShalatModel? jadwal) {
    final nowMin = _now.hour * 60 + _now.minute;
    final pagiDone = progress.isMissionDone('dzikir_pagi');
    final petangDone = progress.isMissionDone('dzikir_petang');
    final asharMin = jadwal == null ? 15 * 60 : _minutes(jadwal.ashar);
    final subuhMin = jadwal == null ? 4 * 60 + 30 : _minutes(jadwal.subuh);
    final tasbih = TasbihStore.load(_now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Dzikir & Doa', style: hHeadline(18)),
        const SizedBox(height: 8),
        _dzikirCard(
          title: 'Dzikir Pagi',
          done: pagiDone,
          available: nowMin >= subuhMin,
          hint: 'Tersedia setelah Subuh',
          waktu: 'pagi',
        ),
        const SizedBox(height: 16),
        _dzikirCard(
          title: 'Dzikir Petang',
          done: petangDone,
          available: nowMin >= asharMin,
          hint: 'Tersedia setelah Ashar',
          waktu: 'petang',
        ),
        const SizedBox(height: 16),
        TactileCard(
          onTap: () async {
            await context.push(AppRoutes.tasbih);
            if (mounted) setState(() {});
          },
          semanticLabel: 'Tasbih Digital',
          child: Row(
            children: [
              _circleIcon(Icons.touch_app_outlined, HC.primaryFixed,
                  HC.primaryContainer, HC.primary),
              const SizedBox(width: 8),
              Expanded(
                child: _titleSub('Tasbih Digital', 'Ketuk untuk menghitung'),
              ),
              HPill(
                text: '${tasbih.count}/${TasbihSnapshot.perRound}',
                size: 14,
                bg: HC.secondaryContainer,
                fg: const Color(0xFF00201B),
                border: HC.secondaryFixedDim,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TactileCard(
          onTap: () => context.push(AppRoutes.doa),
          semanticLabel: 'Doa Harian',
          child: Row(
            children: [
              _circleIcon(Icons.menu_book_outlined, HC.tertiaryFixed,
                  HC.tertiaryFixedDim, HC.tertiary),
              const SizedBox(width: 8),
              Expanded(
                child:
                    _titleSub('Doa Harian', '${DoaHarianData.all.length} doa'),
              ),
              const Icon(Icons.chevron_right, color: HudhudPlay.inkMuted),
            ],
          ),
        ),
      ],
    );
  }

  Widget _circleIcon(IconData icon, Color bg, Color border, Color fg) =>
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 2),
        ),
        child: Icon(icon, size: 22, color: fg),
      );

  Widget _titleSub(String title, String sub) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: hLabel(16, HudhudPlay.ink, weight: FontWeight.w800)),
          Text(sub, style: hBody(12)),
        ],
      );

  Widget _dzikirCard({
    required String title,
    required bool done,
    required bool available,
    required String hint,
    required String waktu,
  }) {
    void open() => context.push('${AppRoutes.dzikir}?waktu=$waktu');
    if (done) {
      return GestureDetector(
        onTap: open,
        child: PlayCard(
          radius: 12,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: HC.secondary, shape: BoxShape.circle),
                child: const Icon(Icons.check, size: 22, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: hLabel(16, HudhudPlay.ink,
                            weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    const HPill(
                        text: '+10 XP',
                        bg: HC.secondaryContainer,
                        fg: Color(0xFF00201B)),
                  ],
                ),
              ),
              Text('Selesai', style: hLabel(12, HC.secondary)),
            ],
          ),
        ),
      );
    }
    return PlayCard(
      radius: 12,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(title,
                          style: hLabel(16, HudhudPlay.ink,
                              weight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 4),
                    const HPill(
                        text: '+10 XP',
                        bg: HC.tertiaryFixed,
                        fg: HC.onTertiaryFixed),
                  ],
                ),
                const SizedBox(height: 2),
                Text(available ? 'Siap dibaca sekarang' : hint,
                    style: hBody(12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PlayButton(
            label: 'Start',
            height: 40,
            padding: 16,
            onPressed: open,
          ),
        ],
      ),
    );
  }
}
