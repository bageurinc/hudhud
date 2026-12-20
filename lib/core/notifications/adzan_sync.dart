import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/notifications/adzan_scheduler.dart';
import 'package:masjid_app/providers/app_settings_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';

/// Pasang ulang notifikasi adzan setelah pengaturan diubah dari UI.
Future<void> resyncAdzan(WidgetRef ref) async {
  final jadwal = ref.read(jadwalShalatProvider).valueOrNull;
  if (jadwal == null) return;
  try {
    await AdzanScheduler.sync(
      jadwal: jadwal,
      settings: ref.read(appSettingsProvider),
      timeZoneId: ref.read(locationProvider).timeZoneId ?? 'Asia/Jakarta',
    );
  } catch (_) {
    // Plugin notifikasi tidak tersedia (mis. di tes); pengaturan tetap tersimpan.
  }
}
