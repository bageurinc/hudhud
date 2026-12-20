import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/core/notifications/notification_permissions.dart';
import 'package:masjid_app/core/router/app_router.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';

/// Halaman pengaturan umum: audio, notifikasi adzan, dan izin sistem yang
/// dibutuhkan supaya alarm adzan benar-benar terjadwal. Tidak ada desain
/// Stitch khusus; gayanya mengikuti layar Pengaturan Adzan.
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
    );
  }

  Future<void> _requestAllPermissions() async {
    final status = await NotificationPermissions.requestAll();
    if (!mounted) return;
    setState(() => _permissions = status);

    if (status.allGood) {
      Fluttertoast.showToast(msg: 'Semua izin sudah aktif');
      return;
    }

    // Dialog izin tidak bisa muncul lagi (sudah ditolak / dibatasi ROM), jadi
    // user langsung diarahkan ke layar pengaturan sistem yang relevan.
    Fluttertoast.showToast(
      msg: status.pendingCount == 1
          ? 'Aktifkan izin lewat pengaturan sistem'
          : '${status.pendingCount} izin perlu diaktifkan di pengaturan sistem',
      toastLength: Toast.LENGTH_LONG,
    );
    final target = status.firstPending;
    if (target != null) await _openSystemSettings(target);
  }

  Future<void> _openSystemSettings(PermissionTarget target) async {
    final opened = await NotificationPermissions.openSettingsFor(target);
    if (!opened && mounted) {
      Fluttertoast.showToast(msg: 'Tidak dapat membuka pengaturan sistem');
    }
    await _refreshPermissions();
  }

  Future<void> _toggleAdzan(bool value) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    if (value) {
      final status = await NotificationPermissions.requestAll();
      if (mounted) setState(() => _permissions = status);
      if (!status.allGood) {
        Fluttertoast.showToast(
          msg: 'Masih ada ${status.pendingCount} izin belum aktif. '
              'Cek bagian "Izin & Baterai" di bawah.',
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
              Text('Pengingat Sebelum Adzan', style: hHeadline(18)),
              const SizedBox(height: 12),
              for (final minutes in kAdzanRemindOptions) ...[
                _OptionTile(
                  label: minutes == 0 ? 'Tidak ada' : '$minutes menit',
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: HudhudPlay.outline, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Aktifkan Autostart', style: hHeadline(18)),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    'Beberapa HP (Xiaomi, Oppo, Vivo, Realme, Samsung) mematikan '
                    'notifikasi terjadwal kalau app tidak diizinkan berjalan otomatis.\n\n'
                    '1. Buka Pengaturan Aplikasi di bawah ini.\n'
                    '2. Pilih menu Autostart / Mulai Otomatis / Jalankan Otomatis.\n'
                    '3. Aktifkan untuk Hudhud.\n'
                    '4. Di menu Baterai, pilih "Tanpa Batasan" / "Jangan optimalkan".',
                    style: hBody(14, color: HudhudPlay.ink),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PlayButton(
                label: 'Buka Pengaturan',
                height: 46,
                labelSize: 14,
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await NotificationPermissions.openSettings();
                },
              ),
              const SizedBox(height: 10),
              PlayButton(
                label: 'Tutup',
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

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: const BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: HC.surfaceHigh, width: 2)),
              ),
              child: IbadahTopBar(
                title: 'Pengaturan Umum',
                centerTitle: false,
                backStyle: BackStyle.circle,
                onBack: () => context.pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  _SectionTitle('Audio Aplikasi'),
                  const SizedBox(height: 12),
                  PlayCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: _SwitchRow(
                      icon: Icons.music_note_outlined,
                      iconBg: HC.tertiaryFixed,
                      iconFg: HC.tertiary,
                      title: 'Audio Bismillah Pembuka',
                      subtitle: 'Putar bacaan bismillah saat aplikasi dibuka',
                      value: settings.bismillahAudioEnabled,
                      onChanged: (v) => notifier.setBismillahAudioEnabled(v),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionTitle('Notifikasi Adzan'),
                  const SizedBox(height: 12),
                  PlayCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SwitchRow(
                          icon: Icons.notifications_active_outlined,
                          iconBg: HC.secondaryContainer,
                          iconFg: HC.onSecondaryFixedVariant,
                          title: 'Notifikasi Adzan',
                          subtitle: 'Bunyi pengingat setiap masuk waktu sholat',
                          value: settings.adzanEnabled,
                          onChanged: _toggleAdzan,
                        ),
                        if (settings.adzanEnabled) ...[
                          const _Divider(),
                          Text('Pilih Waktu Sholat',
                              style: hLabel(14, HudhudPlay.ink)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: AdzanPrayer.all.map((key) {
                              final on = settings.isPrayerOn(key);
                              return _PrayerChip(
                                label: AdzanPrayer.label(key),
                                active: on,
                                onTap: () async {
                                  await notifier.setPrayer(key, !on);
                                  await _applySchedule();
                                },
                              );
                            }).toList(),
                          ),
                          const _Divider(),
                          _TapRow(
                            icon: Icons.schedule,
                            title: 'Pengingat Sebelum Adzan',
                            trailing: settings.adzanRemindMinutes == 0
                                ? 'Tidak ada'
                                : '${settings.adzanRemindMinutes} menit',
                            onTap: _showRemindPicker,
                          ),
                          const _Divider(),
                          _SwitchRow(
                            icon: Icons.volume_up_outlined,
                            title: 'Suara',
                            value: settings.adzanSound,
                            onChanged: (v) => notifier.setAdzanSound(v),
                          ),
                          const _Divider(),
                          _SwitchRow(
                            icon: Icons.vibration,
                            title: 'Getar',
                            value: settings.adzanVibrate,
                            onChanged: (v) => notifier.setAdzanVibrate(v),
                          ),
                          const _Divider(),
                          _TapRow(
                            icon: Icons.tune,
                            title: 'Suara adzan per waktu sholat',
                            onTap: () =>
                                context.push(AppRoutes.pengaturanAdzan),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionTitle('Izin & Baterai'),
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

  Widget _permissionCard() {
    final status = _permissions;
    final allGood = status?.allGood == true;

    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: HPill(
              text: status == null
                  ? 'Memeriksa izin…'
                  : allGood
                      ? 'Semua izin sudah aktif'
                      : '${status.pendingCount} izin belum aktif, adzan bisa tidak muncul',
              icon: allGood ? Icons.check_circle : Icons.error_outline,
              bg: allGood ? HC.secondaryContainer : HC.tertiaryFixed,
              fg: allGood ? HC.onSecondaryFixedVariant : HC.onTertiaryFixed,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ),
          const SizedBox(height: 6),
          _permissionRow(
            title: 'Izin Notifikasi',
            granted: status?.notifications == PermissionLevel.granted,
            onTap: () => _openSystemSettings(PermissionTarget.notifications),
          ),
          const _Divider(margin: 0),
          _permissionRow(
            title: 'Alarm Presisi',
            granted: status?.exactAlarm == PermissionLevel.granted,
            onTap: () => _openSystemSettings(PermissionTarget.exactAlarm),
          ),
          const _Divider(margin: 0),
          _permissionRow(
            title: 'Bebas Optimasi Baterai',
            granted: status?.batteryOptimization == PermissionLevel.granted,
            blocked: status?.batteryOptimization == PermissionLevel.blocked,
            onTap: () =>
                _openSystemSettings(PermissionTarget.batteryOptimization),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PlayButton(
                  label: 'Aktifkan Semua Izin',
                  height: 46,
                  labelSize: 14,
                  leading: const Icon(Icons.verified_user_outlined,
                      color: Colors.white, size: 20),
                  gap: 8,
                  padding: 12,
                  onPressed: _requestAllPermissions,
                ),
              ),
              const SizedBox(width: 10),
              PlayButton.circle(
                icon: const Icon(Icons.help_outline,
                    color: HudhudPlay.ink, size: 22),
                height: 46,
                semanticLabel: 'Cara mengaktifkan autostart',
                onPressed: _showAutostartHint,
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
        ? 'Aktif'
        : blocked
            ? 'Buka pengaturan'
            : 'Belum aktif';
    return InkWell(
      onTap: granted ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(
              granted
                  ? Icons.check_circle
                  : blocked
                      ? Icons.error_outline
                      : Icons.cancel_outlined,
              size: 22,
              color: granted
                  ? HC.secondary
                  : blocked
                      ? HC.tertiary
                      : HC.error,
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text(title, style: hBody(15, color: HudhudPlay.ink))),
            HPill(
              text: label,
              bg: granted ? HC.secondaryContainer : HC.surfaceHigh,
              fg: granted ? HC.onSecondaryFixedVariant : HudhudPlay.inkMuted,
            ),
            if (!granted)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.chevron_right,
                    size: 20, color: HudhudPlay.hint),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: hHeadline(18));
}

class _Divider extends StatelessWidget {
  const _Divider({this.margin = 8});
  final double margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: margin),
        child: const Divider(height: 2, thickness: 2, color: HC.surfaceHigh),
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.bg, required this.fg});
  final IconData icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: fg, size: 22),
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.iconBg,
    this.iconFg,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? iconBg;
  final Color? iconFg;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            if (iconBg != null)
              _IconTile(icon: icon, bg: iconBg!, fg: iconFg!)
            else
              SizedBox(
                  width: 40,
                  child: Icon(icon, size: 22, color: HudhudPlay.inkMuted)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: subtitle == null
                          ? hBody(15, color: HudhudPlay.ink)
                          : hLabel(16, HudhudPlay.ink,
                              weight: FontWeight.w800)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: hBody(13)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            HSwitch(value: value, label: title, onChanged: onChanged),
          ],
        ),
      );
}

class _TapRow extends StatelessWidget {
  const _TapRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                  width: 40,
                  child: Icon(icon, size: 22, color: HudhudPlay.inkMuted)),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(title, style: hBody(15, color: HudhudPlay.ink))),
              if (trailing != null)
                Text(trailing!, style: hLabel(14, HC.primary)),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: HudhudPlay.hint),
            ],
          ),
        ),
      );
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
        color: selected ? HC.primaryFixed.withValues(alpha: 0.5) : Colors.white,
        borderColor: selected ? HudhudPlay.primary : HudhudPlay.outline,
        onTap: onTap,
        semanticLabel: label,
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: hLabel(15, selected ? HC.primary : HudhudPlay.ink)),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: HudhudPlay.primary),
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
  Widget build(BuildContext context) => TactileCard(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        color: active ? HC.primaryFixed : Colors.white,
        borderColor: active ? HudhudPlay.primary : HudhudPlay.outline,
        onTap: onTap,
        semanticLabel: '$label ${active ? 'aktif' : 'nonaktif'}',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (active) ...[
              const Icon(Icons.check, size: 16, color: HC.primary),
              const SizedBox(width: 4),
            ],
            Text(label,
                style: hLabel(14, active ? HC.primary : HudhudPlay.inkMuted)),
          ],
        ),
      );
}
