import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';

/// Pilihan tema user (Akun → Tema): Terang, Gelap, atau Ikuti sistem.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(parse(PreferencesService.themeMode));

  static ThemeMode parse(String value) => switch (value) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };

  void set(ThemeMode mode) {
    state = mode;
    PreferencesService.themeMode = mode.name;
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
    (ref) => ThemeModeNotifier());
