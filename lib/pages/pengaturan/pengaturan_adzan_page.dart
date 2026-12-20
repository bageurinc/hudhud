import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/core/notifications/notification_permissions.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Adzan & Notifikasi (Stitch "Hudhud - Pengaturan Adzan").
class PengaturanAdzanPage extends ConsumerStatefulWidget {
  const PengaturanAdzanPage({super.key, this.audioEnabled = true});

  /// Matikan pemutar audio (tes/screenshot).
  final bool audioEnabled;

  @override
  ConsumerState<PengaturanAdzanPage> createState() =>
      _PengaturanAdzanPageState();
}

class _Voice {
  const _Voice(this.id, this.label, this.asset);
  final String id;
  final String label;
  final String? asset;
}

class _PengaturanAdzanPageState extends ConsumerState<PengaturanAdzanPage> {
  AudioPlayer? _player;
  String? _playing;

  static const _voices = [
    // Rekaman berlisensi bebas, lihat assets/sounds/ADZAN-SOURCES.md.
    // Adzan Subuh diputar lewat sakelar "Adzan Subuh khusus" di bawah.
    _Voice('makkah', 'Aaqib Azeez', 'assets/sounds/adzan.mp3'),
    _Voice('madinah', 'Madinah', null),
    _Voice('mishary', 'Mishary', null),
  ];

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _apply() => resyncAdzan(ref);

  Future<void> _togglePreview(_Voice v) async {
    if (!widget.audioEnabled || v.asset == null) return;
    try {
      _player ??= AudioPlayer();
      if (_playing == v.id) {
        await _player!.stop();
        setState(() => _playing = null);
        return;
      }
      setState(() => _playing = v.id);
      await _player!.setAsset(v.asset!);
      await _player!.play();
      if (mounted && _playing == v.id) setState(() => _playing = null);
    } catch (_) {
      if (mounted) setState(() => _playing = null);
    }
  }

  Future<void> _setEnabled(bool v) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    await notifier.setAdzanEnabled(v);
    if (v) {
      final status = await NotificationPermissions.requestAll();
      if (mounted && !status.allGood) {
        showIbadahToast(
            context, i18n('amalan.izinkan_notifikasi_alarm_agar_adzan'));
      }
    }
    await _apply();
  }

  Future<void> _pickRemind() async {
    final current = ref.read(appSettingsProvider).adzanRemindMinutes;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: HudhudPlay.background,
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Text(i18n('amalan.ingatkan_sebelum_adzan'),
                style: hHeadline(18)),
          ),
          for (final m in kAdzanRemindOptions)
            ListTile(
              title: Text(
                  m == 0
                      ? i18n('amalan.tanpa_pengingat')
                      : i18n('amalan.menit_sebelumnya', args: {'m': '$m'}),
                  style: hLabel(16, HudhudPlay.ink)),
              trailing: m == current
                  ? const Icon(Icons.check, color: HC.secondary)
                  : null,
              onTap: () => Navigator.of(ctx).pop(m),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    await ref.read(appSettingsProvider.notifier).setRemindMinutes(picked);
    await _apply();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appSettingsProvider);
    final location = ref.watch(locationProvider);
    final jadwal = ref.watch(jadwalShalatProvider).valueOrNull;
    final nextId =
        ref.watch(prayerCountdownProvider).valueOrNull?.nextShalat.id;
    final items = jadwal?.toItems() ?? const <ShalatTimeItem>[];
    final remind = s.adzanRemindMinutes == 0
        ? i18n('amalan.tanpa_pengingat_sebelumnya')
        : i18n('amalan.pengingat_menit_sebelumnya',
            args: {'adzanRemindMinutes': '${s.adzanRemindMinutes}'});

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
                title: i18n('amalan.adzan_notifikasi'),
                centerTitle: false,
                backStyle: BackStyle.circle,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  _masterCard(s, location),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                          child: Text(i18n('amalan.jadwal_tipe_pengingat'),
                              style: hHeadline(18))),
                      HPill(
                        text: i18n('amalan.t_5_waktu'),
                        bg: HC.surfaceHigh,
                        fg: HudhudPlay.inkMuted,
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Opacity(
                    opacity: s.adzanEnabled ? 1 : 0.55,
                    child: Column(
                      children: [
                        for (final (i, key) in AdzanPrayer.all.indexed) ...[
                          _prayerCard(
                            s,
                            key,
                            time: i < items.length ? items[i].waktu : '--:--',
                            remind: remind,
                            highlight: nextId == i + 1,
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _voiceCard(s),
                  const SizedBox(height: 24),
                  _extraCard(s),
                  const SizedBox(height: 24),
                  _tipsCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _masterCard(AppSettings s, SavedLocation location) => PlayCard(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: HC.secondaryContainer,
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.notifications_active_outlined,
                  color: HC.onSecondaryFixedVariant, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('amalan.aktifkan_pengingat_sholat'),
                      style: hHeadline(18)),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: i18n('amalan.lokasi_metode_kemenag_ri',
                              args: {'location': '${location.name}'})),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: GestureDetector(
                          onTap: location.loading
                              ? null
                              : () async {
                                  final err = await ref
                                      .read(locationProvider.notifier)
                                      .detect();
                                  if (err != null && mounted) {
                                    showIbadahToast(context, err);
                                  }
                                },
                          child: Text(i18n('amalan.ubah'),
                              style: hLabel(14, HC.primary,
                                      weight: FontWeight.w700)
                                  .copyWith(
                                      decoration: TextDecoration.underline,
                                      decorationColor: HC.primary)),
                        ),
                      ),
                    ]),
                    style: hBody(14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            HSwitch(
                value: s.adzanEnabled,
                label: i18n('amalan.aktifkan_pengingat_sholat'),
                onChanged: _setEnabled),
          ],
        ),
      );

  static const _prayerIcons = {
    AdzanPrayer.subuh: (Icons.wb_twilight, HC.tertiaryFixed, HC.tertiary),
    AdzanPrayer.dzuhur: (
      Icons.light_mode_outlined,
      HC.tertiaryFixed,
      HC.tertiary
    ),
    AdzanPrayer.ashar: (
      Icons.wb_sunny_outlined,
      HC.primaryFixed,
      HC.primaryContainer
    ),
    AdzanPrayer.maghrib: (Icons.bedtime_outlined, HC.primaryFixed, HC.primary),
    AdzanPrayer.isya: (
      Icons.dark_mode_outlined,
      HC.secondaryContainer,
      HC.secondary
    ),
  };

  Widget _prayerCard(AppSettings s, String key,
      {required String time, required String remind, required bool highlight}) {
    final icon = _prayerIcons[key]!;
    final mode = s.modeOf(key);
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: icon.$2, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon.$1, color: icon.$3, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(prayerName(AdzanPrayer.label(key)),
                        style: hLabel(16, HudhudPlay.ink,
                            weight: FontWeight.w800)),
                    GestureDetector(
                      onTap: _pickRemind,
                      child: Text(remind,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: hBody(11)),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: highlight || mode == AdzanMode.adzan
                      ? HC.primaryFixed.withValues(alpha: 0.6)
                      : HC.surfaceHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(time,
                    style: HudhudPlay.text(16,
                        weight: FontWeight.w800,
                        color: highlight || mode == AdzanMode.adzan
                            ? HC.primary
                            : HudhudPlay.ink)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _segmented(key, mode),
        ],
      ),
    );
  }

  Widget _segmented(String key, AdzanMode mode) {
    final opts = [
      (AdzanMode.adzan, Icons.volume_up_outlined, i18n('amalan.mode_adzan')),
      (AdzanMode.bunyi, Icons.notifications_none, i18n('amalan.bunyi')),
      (AdzanMode.senyap, Icons.volume_off_outlined, i18n('amalan.senyap')),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HC.surfaceLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: HudhudPlay.outline, width: 2),
      ),
      child: Row(
        children: [
          for (final (m, icon, label) in opts)
            Expanded(
              child: Semantics(
                button: true,
                selected: mode == m,
                label: i18n('amalan.mode_for', args: {
                  'mode': label,
                  'prayer': prayerName(AdzanPrayer.label(key))
                }),
                child: GestureDetector(
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    await ref
                        .read(appSettingsProvider.notifier)
                        .setMode(key, m);
                    await _apply();
                  },
                  child: Container(
                    height: 30,
                    decoration: BoxDecoration(
                      color: mode == m
                          ? (m == AdzanMode.bunyi
                              ? HC.secondary
                              : m == AdzanMode.adzan
                                  ? HC.primary
                                  : HudhudPlay.inkMuted)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: mode == m
                          ? const Border(
                              bottom: BorderSide(
                                  color: Color(0x33000000), width: 2))
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon,
                            size: 14,
                            color:
                                mode == m ? Colors.white : HudhudPlay.inkMuted),
                        const SizedBox(width: 6),
                        Text(label,
                            style: hLabel(12,
                                mode == m ? Colors.white : HudhudPlay.inkMuted,
                                weight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _voiceCard(AppSettings s) => PlayCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child:
                        Text(i18n('amalan.suara_adzan'), style: hHeadline(18))),
                HPill(
                  text: i18n('amalan.muadzin'),
                  bg: HC.primaryFixed,
                  fg: HC.primary,
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _voices.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _voiceTile(s, _voices[i]),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 2, thickness: 2, color: HC.surfaceHigh),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(i18n('amalan.adzan_subuh_khusus_ash_sholatu'),
                      style: hBody(15, color: HudhudPlay.ink)),
                ),
                const SizedBox(width: 12),
                HSwitch(
                  value: s.adzanSubuhSpecial,
                  label: i18n('amalan.adzan_subuh_khusus'),
                  onChanged: (v) async {
                    await ref
                        .read(appSettingsProvider.notifier)
                        .setSubuhSpecial(v);
                    await _apply();
                  },
                ),
              ],
            ),
          ],
        ),
      );

  Widget _voiceTile(AppSettings s, _Voice v) {
    final active = s.adzanVoice == v.id;
    final available = v.asset != null;
    final playing = _playing == v.id;
    return GestureDetector(
      onTap: !available
          ? () => showIbadahToast(context,
              i18n('amalan.suara_segera_hadir', args: {'label': '${v.label}'}))
          : () async {
              await ref.read(appSettingsProvider.notifier).setVoice(v.id);
              await _apply();
            },
      child: Opacity(
        opacity: available ? 1 : 0.6,
        child: Container(
          width: 150,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                active ? HC.surfaceLow : HC.surfaceLow.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: active ? HC.primary : HudhudPlay.outline, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (active)
                    HPill(
                      text: i18n('amalan.aktif'),
                      bg: Colors.white,
                      fg: HC.primary,
                      border: HudhudPlay.outline,
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    )
                  else if (!available)
                    HPill(
                      text: i18n('amalan.segera'),
                      bg: HC.surfaceHigh,
                      fg: HudhudPlay.inkMuted,
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    ),
                  const Spacer(),
                  if (available)
                    Semantics(
                      button: true,
                      label: playing
                          ? i18n('amalan.hentikan_contoh')
                          : i18n('amalan.putar_contoh',
                              args: {'label': '${v.label}'}),
                      child: GestureDetector(
                        onTap: () => _togglePreview(v),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: active ? HC.primary : Colors.white,
                            shape: BoxShape.circle,
                            border: active
                                ? null
                                : Border.all(
                                    color: HudhudPlay.outline, width: 2),
                          ),
                          child: Icon(
                              playing ? Icons.stop : Icons.play_arrow_outlined,
                              size: 20,
                              color: active ? Colors.white : HudhudPlay.ink),
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(v.label, style: hLabel(16, HudhudPlay.ink)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _extraCard(AppSettings s) {
    final rows = [
      (
        ExtraReminder.beforeEnd,
        Icons.hourglass_bottom,
        HC.primary,
        i18n('amalan.pengingat_sebelum_waktu_habis')
      ),
      (
        ExtraReminder.dzikir,
        Icons.spa_outlined,
        HC.secondary,
        i18n('amalan.dzikir_pagi_petang')
      ),
      (
        ExtraReminder.tilawah,
        Icons.menu_book_outlined,
        HC.tertiary,
        i18n('amalan.tilawah_harian_20_00')
      ),
      (
        ExtraReminder.puasa,
        Icons.calendar_month_outlined,
        HC.primary,
        i18n('amalan.puasa_senin_kamis')
      ),
    ];
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(i18n('amalan.pengingat_tambahan'), style: hHeadline(18)),
          const SizedBox(height: 8),
          for (final (i, r) in rows.indexed) ...[
            if (i > 0)
              const Divider(height: 2, thickness: 2, color: HC.surfaceHigh),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(r.$2, size: 22, color: r.$3),
                  const SizedBox(width: 12),
                  Expanded(
                      child:
                          Text(r.$4, style: hBody(15, color: HudhudPlay.ink))),
                  HSwitch(
                    value: s.isExtraOn(r.$1),
                    label: r.$4,
                    onChanged: (v) async {
                      await ref
                          .read(appSettingsProvider.notifier)
                          .setExtra(r.$1, v);
                      await _apply();
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tipsCard() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: HC.tertiaryFixed.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HC.tertiaryFixedDim, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: HC.tertiaryFixedDim, width: 2),
              ),
              child: ClipOval(
                child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                    fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HPill(
                    text: i18n('amalan.tips_hudhud'),
                    bg: HC.tertiaryFixedDim,
                    fg: HC.onTertiaryFixed,
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  ),
                  const SizedBox(height: 6),
                  Text(i18n('amalan.tips_matikan_mode_hemat_baterai'),
                      style: hBody(15, color: HudhudPlay.ink)),
                ],
              ),
            ),
          ],
        ),
      );
}
