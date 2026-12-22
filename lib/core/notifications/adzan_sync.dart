import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';

/// Penghitung jadwal sholat untuk tanggal mana pun di [location], dipakai
/// penjadwal untuk memasang notifikasi beberapa hari ke depan.
JadwalShalatModel Function(DateTime) prayerTimesFor(SavedLocation location) {
  return (date) => calculatePrayerTimes(
        latitude: location.latitude ?? fallbackLatitude,
        longitude: location.longitude ?? fallbackLongitude,
        date: date,
        timeZoneId: location.timeZoneId ?? kDefaultTimeZoneId,
      );
}

/// Pasang ulang notifikasi adzan setelah pengaturan diubah dari UI.
Future<void> resyncAdzan(WidgetRef ref) async {
  final jadwal = ref.read(jadwalShalatProvider).valueOrNull;
  if (jadwal == null) return;
  final location = ref.read(locationProvider);
  try {
    await AdzanScheduler.sync(
      jadwal: jadwal,
      settings: ref.read(appSettingsProvider),
      timeZoneId: location.timeZoneId ?? kDefaultTimeZoneId,
      jadwalFor: prayerTimesFor(location),
    );
  } catch (_) {
    // Plugin notifikasi tidak tersedia (mis. di tes); pengaturan tetap tersimpan.
  }
}
