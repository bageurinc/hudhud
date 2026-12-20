import 'dart:async';

import 'i18n_test_helper.dart';

/// Semua tes widget memakai teks bahasa Indonesia dari assets/i18n/id/.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  loadI18nForTest('id');
  await testMain();
}
