import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/notifications/adzan_sync.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';

/// Menjaga notifikasi adzan tetap benar: saat app kembali aktif, zona waktu dan
/// lokasi GPS diperiksa ulang lalu jadwal beberapa hari ke depan dipasang lagi.
class AdzanKeeper extends ConsumerStatefulWidget {
  const AdzanKeeper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AdzanKeeper> createState() => _AdzanKeeperState();
}

class _AdzanKeeperState extends ConsumerState<AdzanKeeper>
    with WidgetsBindingObserver {
  DateTime? _lastSync;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final now = DateTime.now();
    final last = _lastSync;
    if (last != null && now.difference(last) < const Duration(minutes: 30)) {
      return;
    }
    _lastSync = now;
    await ref.read(locationProvider.notifier).onResume();
    // Hitung ulang jadwal hari ini (tanggal bisa sudah berganti); pendengar
    // di MyApp lalu memasang ulang notifikasi.
    ref.invalidate(jadwalShalatProvider);
    await ref.read(jadwalShalatProvider.future);
    if (!mounted) return;
    await resyncAdzan(ref);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
