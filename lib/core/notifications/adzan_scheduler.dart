import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:masjid_app/core/i18n/i18n.dart';

/// Suara notifikasi yang dipakai satu waktu sholat.
enum AdzanTone {
  /// Adzan lengkap (`res/raw/adzan.ogg`, iOS `adzan.caf`).
  adzan,

  /// Adzan Subuh dengan "Ash-shalatu khairum minan naum"
  /// (`res/raw/adzan_subuh.ogg`, iOS `adzan_subuh.caf`).
  adzanSubuh,

  /// Bunyi notifikasi bawaan HP.
  bunyi,

  /// Tidak ada notifikasi.
  none;

  /// Pilih suara untuk [prayer] dari pengaturan (mode per waktu sholat dan
  /// sakelar "Adzan Subuh khusus").
  static AdzanTone of(AppSettings settings, String prayer) {
    switch (settings.modeOf(prayer)) {
      case AdzanMode.senyap:
        return AdzanTone.none;
      case AdzanMode.bunyi:
        return AdzanTone.bunyi;
      case AdzanMode.adzan:
        return prayer == AdzanPrayer.subuh && settings.adzanSubuhSpecial
            ? AdzanTone.adzanSubuh
            : AdzanTone.adzan;
    }
  }
}

/// Penjadwal notifikasi adzan harian (lokal, tanpa server).
///
/// Suara adzan asli dipasang sebagai suara notifikasi. Di Android suara
/// channel tidak bisa diganti setelah dibuat, jadi tiap suara punya channel
/// sendiri. Sumber dan lisensi rekaman: `assets/sounds/ADZAN-SOURCES.md`.
class AdzanScheduler {
  AdzanScheduler._();

  /// Channel lama (bunyi bawaan): dipakai untuk mode Bunyi dan pengingat.
  static const String _channelId = 'adzan_daily_channel';
  static const String _channelName = 'Pengingat Sholat';
  static const String _channelDesc =
      'Pengingat sebelum waktu sholat, dzikir, tilawah, dan mode Bunyi';

  static const String _adzanChannelId = 'adzan_voice_v1';
  static const String _subuhChannelId = 'adzan_subuh_voice_v1';

  static const int _adzanIdBase = 7100;
  static const int _remindIdBase = 7200;
  static const int _extraIdBase = 7400;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _ready = false;

  /// Zona waktu terakhir yang dipakai menjadwalkan. Pemanggil tanpa zona
  /// (mis. notifikasi uji coba) tidak boleh mengembalikannya ke Jakarta,
  /// sebab jam sholat dihitung di zona lokasi pengguna.
  static String _zoneId = 'Asia/Jakarta';

  /// Antrean supaya dua `sync` tidak saling menimpa jadwal.
  static Future<void> _queue = Future.value();

  /// Detail notifikasi untuk satu suara. Suara adzan memakai audio alarm
  /// supaya tetap terdengar walau volume notifikasi kecil.
  static NotificationDetails _details(AdzanTone tone) {
    final voice = tone == AdzanTone.adzan || tone == AdzanTone.adzanSubuh;
    final raw = tone == AdzanTone.adzanSubuh ? 'adzan_subuh' : 'adzan';
    return NotificationDetails(
      android: voice
          ? AndroidNotificationDetails(
              tone == AdzanTone.adzanSubuh ? _subuhChannelId : _adzanChannelId,
              tone == AdzanTone.adzanSubuh
                  ? i18n('amalan.adzan_subuh')
                  : i18n('amalan.adzan'),
              channelDescription: i18n('amalan.suara_adzan_saat_masuk_waktu'),
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(raw),
              enableVibration: true,
              audioAttributesUsage: AudioAttributesUsage.alarm,
              category: AndroidNotificationCategory.alarm,
              fullScreenIntent: true,
            )
          : const AndroidNotificationDetails(
              _channelId,
              _channelName,
              channelDescription: _channelDesc,
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
            ),
      // iOS memutar maksimal 30 detik, jadi berkas .caf berisi potongan awal.
      iOS: DarwinNotificationDetails(
        presentSound: true,
        sound: voice ? '$raw.caf' : null,
      ),
    );
  }

  static Future<void> init({String? timeZoneId}) async {
    if (kIsWeb) return;
    if (!_ready) {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      _ready = true;
    }
    if (timeZoneId != null) _zoneId = timeZoneId;
    try {
      tz.setLocalLocation(tz.getLocation(_zoneId));
    } on tz.LocationNotFoundException {
      _zoneId = 'Asia/Jakarta';
      tz.setLocalLocation(tz.getLocation(_zoneId));
    }

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.max,
        playSound: true,
      ),
    );
    for (final (id, name, raw) in [
      (_adzanChannelId, i18n('amalan.adzan'), 'adzan'),
      (_subuhChannelId, i18n('amalan.adzan_subuh'), 'adzan_subuh'),
    ]) {
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          id,
          name,
          description: i18n('amalan.suara_adzan_saat_masuk_waktu'),
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(raw),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    }
  }

  /// Selaraskan jadwal notifikasi dengan pengaturan yang tersimpan.
  /// Dipanggil setiap kali jadwal sholat atau pengaturan berubah.
  static Future<void> sync({
    required JadwalShalatModel jadwal,
    required AppSettings settings,
    String? timeZoneId,
  }) {
    if (kIsWeb) return Future.value();
    final run = _queue.then((_) => _sync(jadwal, settings, timeZoneId));
    _queue = run.catchError((_) {});
    return run;
  }

  static Future<void> _sync(JadwalShalatModel jadwal, AppSettings settings,
      String? timeZoneId) async {
    await init(timeZoneId: timeZoneId);
    await cancelAll();

    if (!settings.adzanEnabled) return;

    await _scheduleExtras(jadwal, settings);

    final times = <String, String>{
      AdzanPrayer.subuh: jadwal.subuh,
      AdzanPrayer.dzuhur: jadwal.dzuhur,
      AdzanPrayer.ashar: jadwal.ashar,
      AdzanPrayer.maghrib: jadwal.maghrib,
      AdzanPrayer.isya: jadwal.isya,
    };

    for (final entry in times.entries) {
      final tone = AdzanTone.of(settings, entry.key);
      if (tone == AdzanTone.none) continue;
      final parts = entry.value.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final label = prayerName(AdzanPrayer.label(entry.key));
      final index = AdzanPrayer.all.indexOf(entry.key);

      await _schedule(
        id: _adzanIdBase + index,
        title: i18n('amalan.waktu_sholat', args: {'label': '$label'}),
        body: i18n('amalan.telah_masuk_waktu_sholat_yuk',
            args: {'label': '$label'}),
        at: _nextInstanceOf(hour, minute),
        payload: 'adzan:${entry.key}',
        tone: tone,
      );

      if (settings.adzanRemindMinutes > 0) {
        final remindAt =
            _minusMinutes(hour, minute, settings.adzanRemindMinutes);
        await _schedule(
          id: _remindIdBase + index,
          title: i18n('amalan.menuju', args: {'label': '$label'}),
          body: i18n('amalan.menit_lagi_masuk_waktu_sholat', args: {
            'adzanRemindMinutes': '${settings.adzanRemindMinutes}',
            'label': '$label'
          }),
          at: _nextInstanceOf(remindAt.$1, remindAt.$2),
          payload: 'adzan_remind:${entry.key}',
        );
      }
    }
  }

  /// Pengingat tambahan: sebelum waktu sholat habis, dzikir pagi/petang,
  /// tilawah 20:00, dan puasa Senin-Kamis (malam sebelumnya).
  static Future<void> _scheduleExtras(
      JadwalShalatModel jadwal, AppSettings settings) async {
    (int, int)? hm(String v) {
      final p = v.split(':');
      if (p.length != 2) return null;
      final h = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      return (h == null || m == null) ? null : (h, m);
    }

    var id = _extraIdBase;
    Future<void> at(String time, int plus, String title, String body,
        {int? weekday}) async {
      final t = hm(time);
      if (t == null) return;
      final s = _minusMinutes(t.$1, t.$2, -plus);
      await _schedule(
        id: id++,
        title: title,
        body: body,
        at: weekday == null
            ? _nextInstanceOf(s.$1, s.$2)
            : _nextWeekday(weekday, s.$1, s.$2),
        payload: 'extra',
        weekly: weekday != null,
      );
    }

    if (settings.isExtraOn(ExtraReminder.beforeEnd)) {
      // Waktu habis = masuk waktu berikutnya; ingatkan 15 menit sebelumnya.
      final ends = [
        (i18n('amalan.subuh'), jadwal.terbit),
        (i18n('amalan.dzuhur'), jadwal.ashar),
        (i18n('amalan.ashar'), jadwal.maghrib),
        (i18n('amalan.maghrib'), jadwal.isya),
      ];
      for (final (label, end) in ends) {
        await at(
            end,
            -15,
            i18n('amalan.waktu_hampir_habis', args: {'label': '$label'}),
            i18n('amalan.sudah_sholat_tinggal_15_menit',
                args: {'label': '$label'}));
      }
    }
    if (settings.isExtraOn(ExtraReminder.dzikir)) {
      await at(jadwal.subuh, 30, i18n('amalan.dzikir_pagi'),
          i18n('amalan.yuk_baca_dzikir_pagi_10'));
      await at(jadwal.ashar, 15, i18n('amalan.dzikir_petang'),
          i18n('amalan.yuk_baca_dzikir_petang_10'));
    }
    if (settings.isExtraOn(ExtraReminder.tilawah)) {
      await at('20:00', 0, i18n('amalan.tilawah_harian'),
          i18n('amalan.luangkan_waktu_membaca_al_qur'));
    }
    if (settings.isExtraOn(ExtraReminder.puasa)) {
      await at('20:00', 0, i18n('amalan.puasa_senin'),
          i18n('amalan.besok_senin_yuk_niat_puasa'),
          weekday: DateTime.sunday);
      await at('20:00', 0, i18n('amalan.puasa_kamis'),
          i18n('amalan.besok_kamis_yuk_niat_puasa'),
          weekday: DateTime.wednesday);
    }
    if (settings.isExtraOn(ExtraReminder.mulk)) {
      await at('21:00', 0, i18n('amalan.al_mulk_malam_ini'),
          i18n('amalan.baca_surah_al_mulk_sebelum'));
    }
  }

  static Future<void> cancelAll() async {
    if (kIsWeb) return;
    for (var i = 0; i < AdzanPrayer.all.length; i++) {
      await _plugin.cancel(_adzanIdBase + i);
      await _plugin.cancel(_remindIdBase + i);
    }
    for (var i = 0; i < 12; i++) {
      await _plugin.cancel(_extraIdBase + i);
    }
  }

  /// Notifikasi uji coba supaya pengguna langsung melihat hasil pengaturannya.
  /// Dengan [sound] = true, suara adzan asli ikut diputar.
  static Future<void> showTestNotification({required bool sound}) async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(
      7300,
      i18n('amalan.notifikasi_adzan_aktif'),
      i18n('amalan.notifikasi_adzan_akan_muncul_setiap'),
      sound
          ? _details(AdzanTone.adzan)
          : const NotificationDetails(
              android: AndroidNotificationDetails(
                _channelId,
                _channelName,
                channelDescription: _channelDesc,
                importance: Importance.max,
                priority: Priority.high,
                playSound: false,
              ),
              iOS: DarwinNotificationDetails(presentSound: false),
            ),
      payload: 'adzan_test',
    );
  }

  /// Jadwalkan satu notifikasi. Kalau izin alarm presisi dicabut, jadwal
  /// diturunkan ke mode inexact supaya notifikasi tetap terpasang.
  static Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime at,
    required String payload,
    bool weekly = false,
    AdzanTone tone = AdzanTone.bunyi,
  }) async {
    final details = _details(tone);
    final match =
        weekly ? DateTimeComponents.dayOfWeekAndTime : DateTimeComponents.time;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        at,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: match,
        payload: payload,
      );
    } on PlatformException catch (e) {
      if (kDebugMode) {
        debugPrint('Alarm presisi tidak tersedia (${e.code}), pakai inexact');
      }
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        at,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: match,
        payload: payload,
      );
    }
  }

  static tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static tz.TZDateTime _nextWeekday(int weekday, int hour, int minute) {
    var at = _nextInstanceOf(hour, minute);
    while (at.weekday != weekday) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }

  static (int, int) _minusMinutes(int hour, int minute, int delta) {
    final total = (hour * 60 + minute - delta) % (24 * 60);
    final safe = total < 0 ? total + 24 * 60 : total;
    return (safe ~/ 60, safe % 60);
  }
}
