import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Nama shalat yang bisa di-toggle notifikasi adzannya.
class AdzanPrayer {
  static const String subuh = 'subuh';
  static const String dzuhur = 'dzuhur';
  static const String ashar = 'ashar';
  static const String maghrib = 'maghrib';
  static const String isya = 'isya';

  static const List<String> all = [subuh, dzuhur, ashar, maghrib, isya];

  static String label(String key) {
    switch (key) {
      case subuh:
        return i18n('amalan.subuh');
      case dzuhur:
        return i18n('amalan.dzuhur');
      case ashar:
        return i18n('amalan.ashar');
      case maghrib:
        return i18n('amalan.maghrib');
      case isya:
        return i18n('amalan.isya');
      default:
        return key;
    }
  }
}

/// Tipe pengingat per waktu sholat di layar Adzan & Notifikasi.
enum AdzanMode { adzan, bunyi, senyap }

/// Pengingat tambahan di luar waktu sholat.
class ExtraReminder {
  static const String beforeEnd = 'before_end';
  static const String dzikir = 'dzikir';
  static const String tilawah = 'tilawah';
  static const String puasa = 'puasa';

  /// Pengingat tantangan Al-Mulk, 21:00 (diatur dari layar Tantangan).
  static const String mulk = 'mulk';
  static const List<String> all = [beforeEnd, dzikir, tilawah, puasa, mulk];
}

/// Pilihan pengingat sebelum adzan, dalam menit. 0 = tidak ada pengingat.
const List<int> kAdzanRemindOptions = [0, 5, 10, 15, 30];

class AppSettings {
  final bool adzanEnabled;
  final Map<String, bool> adzanPrayers;
  final int adzanRemindMinutes;
  final bool adzanSound;
  final bool adzanVibrate;
  final bool bismillahAudioEnabled;

  /// Prayer key -> 'adzan' | 'bunyi' (Senyap = [adzanPrayers] false).
  final Map<String, String> adzanSounds;
  final String adzanVoice;
  final bool adzanSubuhSpecial;
  final Map<String, bool> extraReminders;

  const AppSettings({
    this.adzanSounds = const {},
    this.adzanVoice = 'makkah',
    this.adzanSubuhSpecial = true,
    this.extraReminders = const {
      ExtraReminder.beforeEnd: true,
      ExtraReminder.dzikir: true,
      ExtraReminder.tilawah: false,
      ExtraReminder.puasa: false,
      ExtraReminder.mulk: false,
    },
    this.adzanEnabled = false,
    this.adzanPrayers = const {
      AdzanPrayer.subuh: true,
      AdzanPrayer.dzuhur: true,
      AdzanPrayer.ashar: true,
      AdzanPrayer.maghrib: true,
      AdzanPrayer.isya: true,
    },
    this.adzanRemindMinutes = 0,
    this.adzanSound = true,
    this.adzanVibrate = true,
    this.bismillahAudioEnabled = false,
  });

  bool isPrayerOn(String key) => adzanPrayers[key] ?? false;

  AdzanMode modeOf(String key) {
    if (!isPrayerOn(key)) return AdzanMode.senyap;
    return adzanSounds[key] == 'bunyi' ? AdzanMode.bunyi : AdzanMode.adzan;
  }

  bool isExtraOn(String key) => extraReminders[key] ?? false;

  AppSettings copyWith({
    bool? adzanEnabled,
    Map<String, bool>? adzanPrayers,
    int? adzanRemindMinutes,
    bool? adzanSound,
    bool? adzanVibrate,
    bool? bismillahAudioEnabled,
    Map<String, String>? adzanSounds,
    String? adzanVoice,
    bool? adzanSubuhSpecial,
    Map<String, bool>? extraReminders,
  }) {
    return AppSettings(
      adzanSounds: adzanSounds ?? this.adzanSounds,
      adzanVoice: adzanVoice ?? this.adzanVoice,
      adzanSubuhSpecial: adzanSubuhSpecial ?? this.adzanSubuhSpecial,
      extraReminders: extraReminders ?? this.extraReminders,
      adzanEnabled: adzanEnabled ?? this.adzanEnabled,
      adzanPrayers: adzanPrayers ?? this.adzanPrayers,
      adzanRemindMinutes: adzanRemindMinutes ?? this.adzanRemindMinutes,
      adzanSound: adzanSound ?? this.adzanSound,
      adzanVibrate: adzanVibrate ?? this.adzanVibrate,
      bismillahAudioEnabled:
          bismillahAudioEnabled ?? this.bismillahAudioEnabled,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  static const String _kAdzanEnabled = 'notif_adzan_enabled';
  static const String _kAdzanPrayerPrefix = 'notif_adzan_';
  static const String _kAdzanRemind = 'notif_adzan_remind';
  static const String _kAdzanSound = 'notif_adzan_sound';
  static const String _kAdzanVibrate = 'notif_adzan_vibrate';
  static const String _kSoundPrefix = 'notif_adzan_sound_';
  static const String _kVoice = 'notif_adzan_voice';
  static const String _kSubuhSpecial = 'notif_adzan_subuh_special';
  static const String _kExtraPrefix = 'notif_extra_';

  void _load() {
    final prayers = <String, bool>{
      for (final key in AdzanPrayer.all)
        key: PreferencesService.getBool('$_kAdzanPrayerPrefix$key') ?? true,
    };

    const defaults = AppSettings();
    state = AppSettings(
      adzanSounds: {
        for (final key in AdzanPrayer.all)
          key: PreferencesService.getString('$_kSoundPrefix$key') ?? 'adzan',
      },
      // Pilihan suara 'subuh' lama sudah dilebur ke sakelar Adzan Subuh khusus.
      adzanVoice: switch (PreferencesService.getString(_kVoice)) {
        null || 'subuh' => 'makkah',
        final v => v,
      },
      adzanSubuhSpecial: PreferencesService.getBool(_kSubuhSpecial) ?? true,
      extraReminders: {
        for (final key in ExtraReminder.all)
          key: PreferencesService.getBool('$_kExtraPrefix$key') ??
              defaults.isExtraOn(key),
      },
      adzanEnabled: PreferencesService.getBool(_kAdzanEnabled) ?? false,
      adzanPrayers: prayers,
      adzanRemindMinutes: PreferencesService.getInt(_kAdzanRemind) ?? 0,
      adzanSound: PreferencesService.getBool(_kAdzanSound) ?? true,
      adzanVibrate: PreferencesService.getBool(_kAdzanVibrate) ?? true,
      bismillahAudioEnabled: PreferencesService.bismillahAudioEnabled,
    );
  }

  Future<void> setBismillahAudioEnabled(bool value) async {
    state = state.copyWith(bismillahAudioEnabled: value);
    PreferencesService.bismillahAudioEnabled = value;
  }

  Future<void> setAdzanEnabled(bool value) async {
    state = state.copyWith(adzanEnabled: value);
    await PreferencesService.setBool(_kAdzanEnabled, value);
  }

  Future<void> setPrayer(String key, bool value) async {
    final prayers = Map<String, bool>.from(state.adzanPrayers);
    prayers[key] = value;
    state = state.copyWith(adzanPrayers: prayers);
    await PreferencesService.setBool('$_kAdzanPrayerPrefix$key', value);
  }

  /// Atur tipe pengingat satu waktu sholat (Adzan / Bunyi / Senyap).
  Future<void> setMode(String key, AdzanMode mode) async {
    await setPrayer(key, mode != AdzanMode.senyap);
    if (mode == AdzanMode.senyap) return;
    final sounds = Map<String, String>.from(state.adzanSounds);
    sounds[key] = mode.name;
    state = state.copyWith(adzanSounds: sounds);
    await PreferencesService.setString('$_kSoundPrefix$key', mode.name);
  }

  Future<void> setVoice(String voice) async {
    state = state.copyWith(adzanVoice: voice);
    await PreferencesService.setString(_kVoice, voice);
  }

  Future<void> setSubuhSpecial(bool value) async {
    state = state.copyWith(adzanSubuhSpecial: value);
    await PreferencesService.setBool(_kSubuhSpecial, value);
  }

  Future<void> setExtra(String key, bool value) async {
    final extras = Map<String, bool>.from(state.extraReminders);
    extras[key] = value;
    state = state.copyWith(extraReminders: extras);
    await PreferencesService.setBool('$_kExtraPrefix$key', value);
  }

  Future<void> setRemindMinutes(int minutes) async {
    state = state.copyWith(adzanRemindMinutes: minutes);
    await PreferencesService.setInt(_kAdzanRemind, minutes);
  }

  Future<void> setAdzanSound(bool value) async {
    state = state.copyWith(adzanSound: value);
    await PreferencesService.setBool(_kAdzanSound, value);
  }

  Future<void> setAdzanVibrate(bool value) async {
    state = state.copyWith(adzanVibrate: value);
    await PreferencesService.setBool(_kAdzanVibrate, value);
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier();
});
