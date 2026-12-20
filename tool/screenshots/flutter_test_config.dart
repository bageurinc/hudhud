import 'dart:async';
import 'dart:io';

import 'package:masjid_app/components/hudhud_play.dart';

import '../../test/i18n_test_helper.dart';

/// Bahasa screenshot: `HH_LANG=en fvm flutter test tool/screenshots/...`
/// (default Indonesia). Tema: `HH_THEME=dark` (default terang). Nama file
/// hasil tetap; salin sebelum ganti bahasa atau tema.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  HudhudPlay.dark = Platform.environment['HH_THEME'] == 'dark';
  loadI18nForTest(Platform.environment['HH_LANG'] ?? 'id');
  await testMain();
}
