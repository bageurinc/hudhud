import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:masjid_app/models/jadwal_imsakiah_item.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// State untuk bulan dan tahun yang sedang dipilih di jadwal imsakiah.
final selectedImsakiahDateProvider = StateProvider<DateTime>((ref) {
  return DateTime.now();
});

/// Jadwal imsakiah satu bulan, dihitung lokal dengan rumus dan zona waktu yang
/// sama seperti tab Ibadah supaya jam berbuka selalu sama dengan Maghrib.
final jadwalImsakiahProvider =
    FutureProvider<List<JadwalImsakiahItem>>((ref) async {
  final location = ref.watch(locationProvider);
  final bulan = ref.watch(selectedImsakiahDateProvider);
  final timeZoneId = location.timeZoneId ?? kDefaultTimeZoneId;
  tzdata.initializeTimeZones();
  final zone = tz.getLocation(timeZoneId);
  final now = tz.TZDateTime.now(zone);
  final jumlahHari = DateTime(bulan.year, bulan.month + 1, 0).day;

  return [
    for (var hari = 1; hari <= jumlahHari; hari++)
      () {
        final date = tz.TZDateTime(zone, bulan.year, bulan.month, hari, 12);
        final jadwal = calculatePrayerTimes(
          latitude: location.latitude ?? fallbackLatitude,
          longitude: location.longitude ?? fallbackLongitude,
          date: date,
          timeZoneId: timeZoneId,
        );
        return JadwalImsakiahItem(
          no: hari,
          tanggal: DateFormat('dd MMM', 'id_ID').format(date),
          hari: DateFormat('EEEE', 'id_ID').format(date),
          imsak: jadwal.imsak,
          berbuka: jadwal.maghrib,
          isToday: now.year == date.year &&
              now.month == date.month &&
              now.day == hari,
        );
      }(),
  ];
});

/// Alias backward-compatibility untuk kalender dzulhijjah
@Deprecated('Gunakan jadwalImsakiahProvider')
final kalenderDzulhijjahProvider = FutureProvider<List<List<String>>>((ref) async {
  final items = await ref.watch(jadwalImsakiahProvider.future);
  return items.map((item) => [
    item.no.toString(),
    item.tanggal,
    item.hari,
    item.imsak,
    item.berbuka,
  ]).toList();
});
