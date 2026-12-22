import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/providers/location_provider.dart';

void main() {
  test('prayerTimesFor menghitung jam per tanggal di zona lokasi', () {
    const makassar = SavedLocation(
      latitude: -5.1477,
      longitude: 119.4327,
      timeZoneId: 'Asia/Makassar',
    );
    final calc = prayerTimesFor(makassar);
    final a = calc(DateTime(2026, 12, 22, 12));
    final b = calc(DateTime(2026, 12, 29, 12));
    expect(a.tanggal, '2026-12-22');
    expect(b.tanggal, '2026-12-29');
    // Makassar (WITA): maghrib sekitar 18:xx, bukan jam WIB-nya Jakarta.
    final hour = int.parse(a.maghrib.split(':').first);
    expect(hour, inInclusiveRange(17, 19));
    final isya = int.parse(a.isya.split(':').first);
    expect(isya, inInclusiveRange(18, 20));
  });
}
