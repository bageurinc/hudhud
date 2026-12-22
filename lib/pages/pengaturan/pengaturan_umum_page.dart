import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/components/hudhud_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/language_sheet.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/core/notifications/notification_permissions.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';

/// Halaman pengaturan umum: audio, notifikasi adzan, dan izin sistem yang
/// dibutuhkan supaya alarm adzan benar-benar terjadwal. Mengikuti desain
/// Stitch "Pengaturan Umum - Hudhud".
class PengaturanUmumPage extends ConsumerStatefulWidget {
  const PengaturanUmumPage({super.key});

  @override
  ConsumerState<PengaturanUmumPage> createState() => _PengaturanUmumPageState();
}

class _PengaturanUmumPageState extends ConsumerState<PengaturanUmumPage> {
  NotificationPermissionStatus? _permissions;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applySchedule();
      _refreshPermissions();
    });
  }

  Future<void> _refreshPermissions() async {
    final status = await NotificationPermissions.check();
    if (mounted) setState(() => _permissions = status);
  }

  Future<void> _applySchedule() async {
    final jadwal = ref.read(jadwalShalatProvider).valueOrNull;
    if (jadwal == null) return;
    await AdzanScheduler.sync(
      jadwal: jadwal,
      settings: ref.read(appSettingsProvider),
      timeZoneId: ref.read(locationProvider).timeZoneId ?? kDefaultTimeZoneId,
    );
  }

  Future<void> _requestAllPermissions() async {
    final status = await NotificationPermissions.requestAll();
    if (!mounted) return;
    setState(() => _permissions = status);

    if (status.allGood) {
      HudhudToast.showToast(msg: t('pengaturan.all_granted'));
      return;
    }

    // Dialog izin tidak bisa muncul lagi (sudah ditolak / dibatasi ROM), jadi
    // user langsung diarahkan ke layar pengaturan sistem yang relevan.
    HudhudToast.showToast(
      msg: status.pendingCount == 1
          ? t('pengaturan.toast_enable_one')
          : t('pengaturan.toast_enable_many',
              args: {'count': '${status.pendingCount}'}),
      toastLength: Toast.LENGTH_LONG,
    );
    final target = status.firstPending;
    if (target != null) await _openSystemSettings(target);
  }

  Future<void> _openSystemSettings(PermissionTarget target) async {
    final opened = await NotificationPermissions.openSettingsFor(target);
    if (!opened && mounted) {
      HudhudToast.showToast(msg: t('pengaturan.toast_cannot_open'));
    }
    await _refreshPermissions();
  }

  Future<void> _toggleAdzan(bool value) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    if (value) {
      final status = await NotificationPermissions.requestAll();
      if (mounted) setState(() => _permissions = status);
      if (!status.allGood) {
        HudhudToast.showToast(
          msg: t('pengaturan.toast_still_pending',
              args: {'count': '${status.pendingCount}'}),
          toastLength: Toast.LENGTH_LONG,
        );
      }
    }
    await notifier.setAdzanEnabled(value);
    await _applySchedule();
    if (value && mounted) {
      await AdzanScheduler.showTestNotification(
        sound: ref.read(appSettingsProvider).adzanSound,
      );
    }
  }

  void _showRemindPicker() {
    final settings = ref.read(appSettingsProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HudhudPlay.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        // BottomSheet membatasi tingginya; 6 pilihan + header bisa melebihi
        // batas itu, jadi isinya harus bisa di-scroll.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: HudhudPlay.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(context.t('pengaturan.remind'), style: hHeadline(18)),
              const SizedBox(height: 12),
              for (final minutes in kAdzanRemindOptions) ...[
                _OptionTile(
                  label: minutes == 0
                      ? context.t('pengaturan.remind_none')
                      : context.t('pengaturan.remind_minutes',
                          args: {'count': '$minutes'}),
                  selected: minutes == settings.adzanRemindMinutes,
                  onTap: () async {
                    await ref
                        .read(appSettingsProvider.notifier)
                        .setRemindMinutes(minutes);
                    await _applySchedule();
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showAutostartHint() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: HudhudPlay.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: HudhudPlay.outline, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.t('pengaturan.autostart_title'),
                  style: hHeadline(18)),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    context.t('pengaturan.autostart_body'),
                    style: hBody(14, color: HudhudPlay.ink),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PlayButton(
                label: context.t('pengaturan.open_settings'),
                height: 46,
                labelSize: 14,
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await NotificationPermissions.openSettings();
                },
              ),
              const SizedBox(height: 10),
              PlayButton(
                label: context.t('common.close'),
                height: 46,
                labelSize: 14,
                variant: PlayButtonVariant.secondary,
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final status = _permissions;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            _Header(onBack: () => context.pop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                children: [
                  _SectionHeading(
                    icon: Icons.language,
                    bg: _primaryFill,
                    fg: Colors.white,
                    edge: _primaryEdge,
                    title: context.t('pengaturan.language'),
                    subtitle: context.t('pengaturan.language_sub'),
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    onTap: () => showLanguageSheet(context),
                    child: Row(
                      children: [
                        _Tile(
                          icon: Icons.translate,
                          bg: HC.primaryFixed,
                          fg: HC.primary,
                          edge: HC.primaryFixedDim,
                          size: 40,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(context.t('pengaturan.app_language'),
                              style: _title),
                        ),
                        _ValuePill(
                          text: currentLanguageName(context),
                          bg: HC.primaryFixed,
                          fg: HC.onPrimaryFixedVariant,
                          size: 12,
                          chevron: 18,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeading(
                    icon: Icons.music_note,
                    bg: _goldFill,
                    fg: _goldInk,
                    edge: HC.tertiaryStrong,
                    title: context.t('pengaturan.audio'),
                    subtitle: context.t('pengaturan.audio_sub'),
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    child: _SwitchRow(
                      icon: Icons.music_note,
                      tileBg: HC.tertiaryFixed,
                      tileFg: HC.tertiary,
                      tileEdge: HC.tertiaryFixedDim,
                      title: context.t('pengaturan.bismillah'),
                      subtitle: context.t('pengaturan.bismillah_sub'),
                      value: settings.bismillahAudioEnabled,
                      onChanged: (v) => notifier.setBismillahAudioEnabled(v),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeading(
                    icon: Icons.notifications_active,
                    bg: HC.secondaryStrong,
                    fg: Colors.white,
                    edge: HC.secondaryEdgeStrong,
                    title: context.t('pengaturan.adzan'),
                    subtitle: context.t('pengaturan.adzan_section_sub'),
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SwitchRow(
                          icon: Icons.notifications_active,
                          tileBg: HC.secondaryFixed,
                          tileFg: HC.onSecondaryFixedVariant,
                          tileEdge: HC.secondaryFixedDim,
                          title: context.t('pengaturan.adzan'),
                          subtitle: context.t('pengaturan.adzan_sub'),
                          value: settings.adzanEnabled,
                          onChanged: _toggleAdzan,
                        ),
                        if (settings.adzanEnabled) ...[
                          _rule(),
                          Text(context.t('pengaturan.choose_prayers'),
                              style: hLabel(12, HudhudPlay.ink,
                                  weight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: AdzanPrayer.all.map((key) {
                              final on = settings.isPrayerOn(key);
                              return _PrayerChip(
                                label: prayerName(AdzanPrayer.label(key)),
                                active: on,
                                onTap: () async {
                                  await notifier.setPrayer(key, !on);
                                  await _applySchedule();
                                },
                              );
                            }).toList(),
                          ),
                          _rule(),
                          _SubRow(
                            icon: Icons.schedule,
                            iconColor: HC.primary,
                            title: context.t('pengaturan.remind'),
                            onTap: _showRemindPicker,
                            trailing: _ValuePill(
                              text: settings.adzanRemindMinutes == 0
                                  ? context.t('pengaturan.remind_none')
                                  : context
                                      .t('pengaturan.remind_minutes', args: {
                                      'count': '${settings.adzanRemindMinutes}'
                                    }),
                              bg: HC.primaryFixed,
                              fg: HC.onPrimaryFixedVariant,
                              size: 11,
                              chevron: 15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SubRow(
                            icon: Icons.volume_up,
                            iconColor: HC.secondary,
                            title: context.t('pengaturan.sound'),
                            trailing: HSwitch(
                              value: settings.adzanSound,
                              label: context.t('pengaturan.sound'),
                              onChanged: (v) => notifier.setAdzanSound(v),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SubRow(
                            icon: Icons.vibration,
                            iconColor: HC.tertiary,
                            title: context.t('pengaturan.vibrate'),
                            trailing: HSwitch(
                              value: settings.adzanVibrate,
                              label: context.t('pengaturan.vibrate'),
                              onChanged: (v) => notifier.setAdzanVibrate(v),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SubRow(
                            icon: Icons.tune,
                            iconColor: HC.primary,
                            title: context.t('pengaturan.per_prayer_sound'),
                            onTap: () =>
                                context.push(AppRoutes.pengaturanAdzan),
                            trailing: Icon(Icons.chevron_right,
                                size: 18, color: HudhudPlay.inkMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeading(
                    icon: Icons.verified_user,
                    bg: HC.primaryContainer,
                    fg: Colors.white,
                    edge: _primaryEdge,
                    title: context.t('pengaturan.permissions'),
                    subtitle: context.t('pengaturan.permissions_sub'),
                    trailing: _CountBadge(
                      text: status == null
                          ? '…'
                          : context.t('pengaturan.perm_count', args: {
                              'done': '${3 - status.pendingCount}',
                              'total': '3',
                            }),
                      ok: status?.allGood == true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _permissionCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rule() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Divider(
            height: 1,
            thickness: 1,
            color: HudhudPlay.outline.withValues(alpha: 0.6)),
      );

  Widget _permissionCard() {
    final status = _permissions;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _permissionRow(
            title: context.t('pengaturan.perm_notifications'),
            granted: status?.notifications == PermissionLevel.granted,
            onTap: () => _openSystemSettings(PermissionTarget.notifications),
          ),
          const SizedBox(height: 8),
          _permissionRow(
            title: context.t('pengaturan.perm_exact_alarm'),
            granted: status?.exactAlarm == PermissionLevel.granted,
            onTap: () => _openSystemSettings(PermissionTarget.exactAlarm),
          ),
          const SizedBox(height: 8),
          _permissionRow(
            title: context.t('pengaturan.perm_battery'),
            granted: status?.batteryOptimization == PermissionLevel.granted,
            blocked: status?.batteryOptimization == PermissionLevel.blocked,
            onTap: () =>
                _openSystemSettings(PermissionTarget.batteryOptimization),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: PlayButton(
                  label: context.t('pengaturan.enable_all').toUpperCase(),
                  height: 48,
                  labelSize: 14,
                  leading: const Icon(Icons.verified_user,
                      color: Colors.white, size: 18),
                  gap: 8,
                  padding: 12,
                  onPressed: _requestAllPermissions,
                ),
              ),
              const SizedBox(width: 10),
              _HelpButton(
                label: context.t('pengaturan.autostart_how'),
                onTap: _showAutostartHint,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _permissionRow({
    required String title,
    required bool granted,
    bool blocked = false,
    VoidCallback? onTap,
  }) {
    final label = granted
        ? context.t('pengaturan.granted')
        : blocked
            ? context.t('pengaturan.open_settings_short')
            : context.t('pengaturan.not_granted');
    final tone = granted ? HC.secondaryStrong : HC.error;
    return InkWell(
      onTap: granted ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: granted
              ? HC.secondaryFixed.withValues(alpha: 0.3)
              : HC.errorContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tone.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                  color: granted ? HC.secondaryStrong : HC.error,
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(granted ? Icons.check : Icons.close,
                  size: 15,
                  color: granted || !HudhudPlay.dark
                      ? Colors.white
                      : HC.errorContainer),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(title,
                    style:
                        hLabel(14, HudhudPlay.ink, weight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: granted ? HC.secondaryFixed : HC.errorContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(label,
                  style: hLabel(
                      11,
                      granted
                          ? HC.onSecondaryFixedVariant
                          : HC.onErrorContainer,
                      weight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

// Isi tombol Stitch (primary/secondary) tetap gelap di kedua tema.
const _primaryFill = BerandaColors.primaryStrong;
const _primaryEdge = Color(0xFF80290E);
const _goldFill = Color(0xFFFFC244);
const _goldInk = Color(0xFF271900);

TextStyle get _title =>
    hLabel(14, HudhudPlay.ink, weight: FontWeight.w800, height: 20 / 14);

/// Bilah atas Stitch: tombol kembali 3D, judul + subjudul, lencana "Sistem".
class _Header extends StatelessWidget {
  const _Header({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: HudhudPlay.background,
          border: Border(
              bottom: BorderSide(
                  color: HudhudPlay.outline.withValues(alpha: 0.6), width: 2)),
        ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: context.t('common.back'),
              child: GestureDetector(
                onTap: onBack,
                child: Container(
                  width: 40,
                  height: 40,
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
                  child:
                      Icon(Icons.arrow_back, size: 20, color: HudhudPlay.ink),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('pengaturan.title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(20,
                          weight: FontWeight.w800,
                          color: HudhudPlay.ink,
                          height: 28 / 20)),
                  Text(context.t('pengaturan.subtitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(11,
                          weight: FontWeight.w600,
                          color: HudhudPlay.inkMuted,
                          height: 14 / 11)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: HC.secondaryFixed,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: HC.secondaryStrong.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune, size: 15, color: HC.onSecondaryFixedVariant),
                  const SizedBox(width: 4),
                  Text(context.t('pengaturan.badge'),
                      style: hLabel(11, HC.onSecondaryFixedVariant,
                          weight: FontWeight.w800, height: 14 / 11)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.edge,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final Color edge;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _Tile(icon: icon, bg: bg, fg: fg, edge: edge, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _title),
                Text(subtitle,
                    style: hBody(11, color: HudhudPlay.inkMuted)
                        .copyWith(height: 14 / 11)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      );
}

/// Kotak ikon 3D dengan tepi bawah 4px.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.edge,
    required this.size,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final Color edge;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border(bottom: BorderSide(color: edge, width: 4)),
        ),
        child: Icon(icon, color: fg, size: size >= 44 ? 22 : 20),
      );
}

/// Kartu putih ber-border 2px; [onTap] menambah tepi bawah 4px ala tombol.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: HudhudPlay.outline, width: 2);
    final box = Container(
      padding: EdgeInsets.symmetric(
          horizontal: 16, vertical: onTap == null ? 16 : 14),
      decoration: BoxDecoration(
        color: HudhudPlay.surface,
        borderRadius: BorderRadius.circular(16),
        border: onTap == null
            ? Border.fromBorderSide(side)
            : Border(
                top: side,
                left: side,
                right: side,
                bottom: BorderSide(color: HudhudPlay.outline, width: 4)),
      ),
      child: child,
    );
    return onTap == null
        ? box
        : GestureDetector(
            behavior: HitTestBehavior.opaque, onTap: onTap, child: box);
  }
}

class _ValuePill extends StatelessWidget {
  const _ValuePill({
    required this.text,
    required this.bg,
    required this.fg,
    required this.size,
    required this.chevron,
  });

  final String text;
  final Color bg;
  final Color fg;
  final double size;
  final double chevron;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(size == 12 ? 12 : 10, 4, 6, 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text,
                style:
                    hLabel(size, fg, weight: FontWeight.w800, height: 16 / 12)),
            Icon(Icons.chevron_right, size: chevron, color: fg),
          ],
        ),
      );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.text, required this.ok});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final fg = ok ? HC.onSecondaryFixedVariant : HC.onErrorContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: ok ? HC.secondaryFixed : HC.errorContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
                color: ok ? HC.secondary : HC.error, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(text,
              style: hLabel(11, fg, weight: FontWeight.w800, height: 14 / 11)),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.tileBg,
    required this.tileFg,
    required this.tileEdge,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color tileBg;
  final Color tileFg;
  final Color tileEdge;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _Tile(icon: icon, bg: tileBg, fg: tileFg, edge: tileEdge, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _title),
                Text(subtitle,
                    style: hBody(11, color: HudhudPlay.inkMuted)
                        .copyWith(height: 14 / 11)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          HSwitch(value: value, label: title, onChanged: onChanged),
        ],
      );
}

/// Baris dalam kartu Notifikasi Adzan: latar lembut, border 1px.
class _SubRow extends StatelessWidget {
  const _SubRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: HC.surfaceLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudhudPlay.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: hLabel(14, HudhudPlay.ink, weight: FontWeight.w700))),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
    return onTap == null
        ? row
        : GestureDetector(
            behavior: HitTestBehavior.opaque, onTap: onTap, child: row);
  }
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: HudhudPlay.outline, width: 2);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: HC.surfaceLow,
            borderRadius: BorderRadius.circular(12),
            border: Border(
                top: side,
                left: side,
                right: side,
                bottom: BorderSide(color: HudhudPlay.outline, width: 4)),
          ),
          child: Icon(Icons.help_outline, size: 20, color: HudhudPlay.inkMuted),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TactileCard(
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        color: selected
            ? HC.primaryFixed.withValues(alpha: 0.5)
            : HudhudPlay.surface,
        borderColor: selected ? HudhudPlay.primary : HudhudPlay.outline,
        onTap: onTap,
        semanticLabel: label,
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: hLabel(15, selected ? HC.primary : HudhudPlay.ink)),
            ),
            if (selected) Icon(Icons.check_circle, color: HudhudPlay.primary),
          ],
        ),
      );
}

class _PrayerChip extends StatelessWidget {
  const _PrayerChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: active,
        label:
            '$label ${context.t(active ? 'pengaturan.chip_on' : 'pengaturan.chip_off')}',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.fromLTRB(14, 6, 14, active ? 2 : 6),
            decoration: BoxDecoration(
              color: active ? _primaryFill : HC.surfaceLow,
              borderRadius: BorderRadius.circular(999),
              border: active
                  ? const Border(
                      bottom: BorderSide(color: _primaryEdge, width: 4))
                  : Border.all(color: HudhudPlay.outline, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) ...[
                  const Icon(Icons.check, size: 15, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                Text(label,
                    style: hLabel(
                        12, active ? Colors.white : HudhudPlay.inkMuted,
                        weight: active ? FontWeight.w800 : FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}
