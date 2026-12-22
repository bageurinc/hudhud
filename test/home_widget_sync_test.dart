import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/widget/home_widget_sync.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';

void main() {
  test('payload widget: 5 waktu per hari, urut, dengan nama dan teks', () {
    final day = DateTime.utc(2026, 12, 22, 3);
    final days = [
      for (var i = 0; i < 3; i++)
        calculatePrayerTimes(
          latitude: -6.2088,
          longitude: 106.8456,
          date: day.add(Duration(days: i)),
        ),
    ];
    final payload = buildWidgetPayload(
      days: days,
      firstDay: day,
      timeZoneId: 'Asia/Jakarta',
      locationName: 'Jakarta',
      themeMode: ThemeMode.dark,
      nameOf: (k) => 'n:$k',
      textOf: (k) => 't:$k',
    );
    final times = payload['times'] as List;
    expect(times.length, 15);
    expect(payload['mode'], 'dark');
    expect(payload['next'], 't:next');
    expect(times.first['n'], 'n:Subuh');
    final stamps = [for (final t in times) t['t'] as int];
    expect(stamps, orderedEquals([...stamps]..sort()));
    // Subuh Jakarta ~04:3x WIB = ~21:3x UTC hari sebelumnya.
    final subuh = DateTime.fromMillisecondsSinceEpoch(stamps.first, isUtc: true);
    expect(subuh.hour, inInclusiveRange(20, 22));
  });
}
