import 'dart:async';
import 'dart:io';

import '../../test/i18n_test_helper.dart';

/// Bahasa screenshot: `HH_LANG=en fvm flutter test tool/screenshots/...`
/// (default Indonesia). Nama file hasil tetap; salin sebelum ganti bahasa.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  loadI18nForTest(Platform.environment['HH_LANG'] ?? 'id');
  await testMain();
}
