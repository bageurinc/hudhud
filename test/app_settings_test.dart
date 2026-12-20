import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  test('default: adzan mati, semua waktu sholat hidup', () {
    final notifier = AppSettingsNotifier();
    final settings = notifier.state;

    expect(settings.adzanEnabled, isFalse);
    for (final key in AdzanPrayer.all) {
      expect(settings.isPrayerOn(key), isTrue, reason: key);
    }
    expect(settings.adzanRemindMinutes, 0);
  });

  test('pengaturan tersimpan dan terbaca ulang', () async {
    final notifier = AppSettingsNotifier();
    await notifier.setAdzanEnabled(true);
    await notifier.setPrayer(AdzanPrayer.subuh, false);
    await notifier.setRemindMinutes(10);

    final reloaded = AppSettingsNotifier().state;
    expect(reloaded.adzanEnabled, isTrue);
    expect(reloaded.isPrayerOn(AdzanPrayer.subuh), isFalse);
    expect(reloaded.isPrayerOn(AdzanPrayer.dzuhur), isTrue);
    expect(reloaded.adzanRemindMinutes, 10);
  });

  test('label waktu sholat tidak pernah kosong', () {
    for (final key in AdzanPrayer.all) {
      expect(AdzanPrayer.label(key), isNotEmpty);
    }
  });

  test('suara notifikasi mengikuti mode per waktu sholat', () async {
    final notifier = AppSettingsNotifier();
    var s = notifier.state;
    expect(AdzanTone.of(s, AdzanPrayer.dzuhur), AdzanTone.adzan);
    expect(AdzanTone.of(s, AdzanPrayer.subuh), AdzanTone.adzanSubuh);

    await notifier.setSubuhSpecial(false);
    await notifier.setMode(AdzanPrayer.ashar, AdzanMode.bunyi);
    await notifier.setMode(AdzanPrayer.isya, AdzanMode.senyap);
    s = notifier.state;
    expect(AdzanTone.of(s, AdzanPrayer.subuh), AdzanTone.adzan);
    expect(AdzanTone.of(s, AdzanPrayer.ashar), AdzanTone.bunyi);
    expect(AdzanTone.of(s, AdzanPrayer.isya), AdzanTone.none);
  });

  test('pilihan suara lama "subuh" dibaca sebagai suara utama', () async {
    SharedPreferences.setMockInitialValues({'notif_adzan_voice': 'subuh'});
    await PreferencesService.init();
    expect(AppSettingsNotifier().state.adzanVoice, 'makkah');
  });
}
