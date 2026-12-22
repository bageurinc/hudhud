import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/theme_mode_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _widgetChannel = MethodChannel('hudhud/widget');

/// Waktu sholat wajib yang tampil di widget layar utama.
const kWidgetPrayers = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];

/// Jumlah hari jadwal yang dikirim ke widget, supaya widget tetap benar
/// beberapa hari walau app tidak dibuka.
const kWidgetDays = 3;

/// Susun data widget (JSON) dari jadwal tiap hari. Waktu dikirim sebagai epoch
/// milidetik absolut di zona waktu [timeZoneId], jadi widget native cukup
/// membandingkan dengan jam sekarang tanpa menghitung ulang.
Map<String, dynamic> buildWidgetPayload({
  required List<JadwalShalatModel> days,
  required DateTime firstDay,
  required String timeZoneId,
  required String locationName,
  required ThemeMode themeMode,
  required String Function(String) nameOf,
  required String Function(String) textOf,
}) {
  tzdata.initializeTimeZones();
  final zone = tz.getLocation(timeZoneId);
  final base = tz.TZDateTime.from(firstDay, zone);
  final times = <Map<String, dynamic>>[];
  for (var i = 0; i < days.length; i++) {
    final items = {
      'Subuh': days[i].subuh,
      'Dzuhur': days[i].dzuhur,
      'Ashar': days[i].ashar,
      'Maghrib': days[i].maghrib,
      'Isya': days[i].isya,
    };
    for (final key in kWidgetPrayers) {
      final parts = items[key]!.split(':');
      final at = tz.TZDateTime(zone, base.year, base.month, base.day + i,
          int.parse(parts[0]), int.parse(parts[1]));
      times.add({
        'k': key,
        'n': nameOf(key),
        't': at.millisecondsSinceEpoch,
      });
    }
  }
  return {
    'mode': themeMode.name,
    'location': locationName,
    'next': textOf('next'),
    'until': textOf('until'),
    'open': textOf('open'),
    'times': times,
  };
}

/// Kirim data ke widget Android. Aman dipanggil di mana pun: di platform lain
/// atau di tes, kegagalan channel diabaikan.
class HomeWidgetSync {
  static String? _last;

  static Future<void> push(Map<String, dynamic> payload) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final json = jsonEncode(payload);
    if (json == _last) return;
    _last = json;
    try {
      await _widgetChannel.invokeMethod('update', json);
    } catch (_) {
      _last = null;
    }
  }
}

/// Dipantau dari `MyApp`: tiap jadwal, lokasi, tema, atau bahasa berubah,
/// widget layar utama ikut diperbarui. Parameter = kode bahasa aktif.
final homeWidgetSyncProvider =
    Provider.family<void, String>((ref, languageCode) {
  final jadwal = ref.watch(jadwalShalatProvider).valueOrNull;
  final location = ref.watch(locationProvider);
  final themeMode = ref.watch(themeModeProvider);
  if (jadwal == null) return;
  final zoneId = location.timeZoneId ?? kDefaultTimeZoneId;
  try {
    tzdata.initializeTimeZones();
    final now = tz.TZDateTime.now(tz.getLocation(zoneId));
    final days = [
      for (var i = 0; i < kWidgetDays; i++)
        calculatePrayerTimes(
          latitude: location.latitude ?? fallbackLatitude,
          longitude: location.longitude ?? fallbackLongitude,
          date: now.add(Duration(days: i)),
          timeZoneId: zoneId,
        ),
    ];
    HomeWidgetSync.push(buildWidgetPayload(
      days: days,
      firstDay: now,
      timeZoneId: zoneId,
      locationName: location.name,
      themeMode: themeMode,
      nameOf: prayerName,
      textOf: (key) => t('beranda.widget.$key'),
    ));
  } catch (_) {
    // Koordinat/zona tidak valid: widget tetap memakai data terakhir.
  }
});
