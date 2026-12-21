import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/gamification/progress_sync.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/jadwal_shalat_model.dart';
import 'package:masjid_app/pages/dashboard/component/beranda_widgets.dart';
import 'package:masjid_app/pages/dashboard/dashboard_page.dart';
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/notifikasi_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('bar statistik memuat lokasi panjang di layar sempit',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: StatBar(
              streak: 0,
              gems: 0,
              hearts: 5,
              location: 'Pasir Jaya, Kota Tangerang',
              onLocation: () => tapped = true,
            ),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Pasir Jaya, Kota Tangerang'));
    expect(tapped, isTrue);
  });

  final items = JadwalShalatModel(
    imsak: '04:20',
    subuh: '04:30',
    terbit: '05:45',
    dzuhur: '11:55',
    ashar: '15:12',
    maghrib: '17:58',
    isya: '19:10',
  ).toItems();

  group('resolvePrayerStates', () {
    test('menandai sholat terakhir yang sudah masuk waktunya', () {
      final r =
          resolvePrayerStates(items, items[2], const Duration(hours: 1), {1});
      expect(r.markTarget?.label, 'Dzuhur');
      expect(r.states[1], PrayerBubbleState.done);
      expect(r.states[2], PrayerBubbleState.pending);
      expect(r.states[3], PrayerBubbleState.current);
    });

    test('tidak ada target bila semua yang sudah waktunya ditandai', () {
      final r = resolvePrayerStates(
          items, items[2], const Duration(hours: 1), {1, 2});
      expect(r.markTarget, isNull);
    });

    test('Subuh berikutnya: sebelum Subuh belum ada yang masuk waktu', () {
      final r =
          resolvePrayerStates(items, items[0], const Duration(hours: 2), {});
      expect(r.markTarget, isNull);
    });

    test('Subuh berikutnya setelah Isya: Isya bisa ditandai', () {
      final r = resolvePrayerStates(
          items, items[0], const Duration(hours: 8), {1, 2, 3, 4});
      expect(r.markTarget?.label, 'Isya');
    });
  });

  group('QuranJourney', () {
    test('tanpa riwayat mulai dari Al-Fatihah', () {
      final j = QuranJourney.fromLastRead();
      expect(j.done, isEmpty);
      expect(j.currentLabel, 'Mulai: Al-Fatihah ayat 1');
    });

    test('segmen 10 ayat di sekitar bacaan terakhir', () {
      final j = QuranJourney.fromLastRead(
          surah: 'Al-Kahfi', ayat: 23, totalAyat: 110);
      expect(j.done, ['Al-Kahfi 1-10', 'Al-Kahfi 11-20']);
      expect(j.currentLabel, 'Lanjut: Al-Kahfi ayat 24');
      expect(j.locked, ['Al-Kahfi 31-40', 'Al-Kahfi 41-50']);
    });

    test('segmen terkunci berhenti di akhir surah', () {
      final j =
          QuranJourney.fromLastRead(surah: 'Al-Ikhlas', ayat: 2, totalAyat: 4);
      expect(j.locked, isEmpty);
      expect(j.currentLabel, 'Lanjut: Al-Ikhlas ayat 3');
    });
  });

  group('DailyProgressNotifier', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'daily_target': 5});
      await PreferencesService.init();
    });

    test('misi dan sholat menambah XP, streak, dan sisa amalan', () {
      final n = DailyProgressNotifier(clock: () => DateTime(2026, 12, 20, 9));
      n.toggleMission(DailyMission.all.first);
      n.markPrayer(1);
      expect(n.state.totalXp, 20 + kPrayerXp);
      expect(n.state.streak, 1);
      expect(n.state.amalanRemaining, 3);

      n.toggleMission(DailyMission.all.first);
      expect(n.state.totalXp, kPrayerXp);
      expect(n.state.isMissionDone(DailyMission.all.first.id), isFalse);
    });

    test('streak bertambah di hari berikutnya dan disimpan', () {
      var now = DateTime(2026, 12, 20, 9);
      final n = DailyProgressNotifier(clock: () => now);
      n.markPrayer(1);
      now = DateTime(2026, 12, 21, 9);
      n.markPrayer(1);
      expect(n.state.streak, 2);
      expect(n.state.prayersDone, {1});

      final reloaded = DailyProgressNotifier(clock: () => now);
      expect(reloaded.state.streak, 2);
      expect(reloaded.state.totalXp, 2 * kPrayerXp);
    });
  });

  testWidgets('DashboardPage memakai HudhudPullToRefresh dan aman saat gagal',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jadwalShalatProvider.overrideWith((_) async => throw Exception('net')),
          leagueProvider.overrideWith((_) async => throw Exception('net')),
        ],
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
    await tester.pump();

    expect(find.byType(HudhudPullToRefresh), findsOneWidget);
    // Tarik ke bawah untuk memicu refresh.
    await tester.drag(find.byType(ListView), const Offset(0, 140));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Sudah diperbarui!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 250));
  });

  test('notifikasiUnreadCountProvider menghitung notifikasi belum dibaca', () {
    final container = ProviderContainer(
      overrides: [
        notifikasiListProvider.overrideWith((_) async => [
              {'id': 1, 'is_read': false},
              {'id': 2, 'is_read': true},
              {'id': 3, 'read': 0},
              {'id': 4, 'read': 1},
            ]),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(notifikasiUnreadCountProvider), 0);
    return container.read(notifikasiListProvider.future).then((_) {
      expect(container.read(notifikasiUnreadCountProvider), 2);
    });
  });
}
