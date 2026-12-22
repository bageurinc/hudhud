import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/network/api_client.dart';
import 'package:masjid_app/providers/quran_provider.dart';

/// Bergantung pada bahasa aktif: ganti bahasa membuat ulang client dan semua
/// provider yang menontonnya, sehingga konten server dimuat ulang dalam bahasa baru.
final apiClientProvider = Provider<ApiClient>((ref) {
  ref.watch(quranLangProvider);
  return ApiClient();
});
