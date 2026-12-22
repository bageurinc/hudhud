import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/i18n/i18n.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/location_provider.dart';

class _City {
  const _City(this.name, this.lat, this.lng, this.zone, this.label, this.utc);
  final String name;
  final double lat;
  final double lng;
  final String zone;
  final String label;
  final int utc;
}

const _cities = <_City>[
  _City('Jakarta', -6.2088, 106.8456, 'Asia/Jakarta', 'WIB', 7),
  _City('Makassar', -5.1477, 119.4327, 'Asia/Makassar', 'WITA', 8),
  _City('Kupang', -10.1772, 123.6070, 'Asia/Makassar', 'WITA', 8),
  _City('Jayapura', -2.5916, 140.6690, 'Asia/Jayapura', 'WIT', 9),
];

/// Lembar "Pilih Lokasi Sholat" (Stitch Beranda): GPS perangkat atau kota populer.
Future<void> showLocationSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HudhudPlay.background,
      showDragHandle: true,
      builder: (_) => const _LocationSheet(),
    );

class _LocationSheet extends ConsumerStatefulWidget {
  const _LocationSheet();

  @override
  ConsumerState<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends ConsumerState<_LocationSheet> {
  String? _error;

  Future<void> _gps() async {
    setState(() => _error = null);
    final error = await ref.read(locationProvider.notifier).detect();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = error);
    }
  }

  Future<void> _city(_City c) async {
    await ref.read(locationProvider.notifier).setManualLocation(
        name: c.name, latitude: c.lat, longitude: c.lng, timeZoneId: c.zone);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(locationProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('beranda.location.title'),
                        style: hHeadline(22)),
                    const SizedBox(height: 2),
                    Text(context.t('beranda.location.subtitle'),
                        style: hBody(13)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              TactileCard(
                semanticLabel: context.t('common.close'),
                padding: const EdgeInsets.all(8),
                radius: 12,
                onTap: () => Navigator.pop(context),
                child: Icon(Icons.close_rounded, size: 20, color: HudhudPlay.ink),
              ),
            ]),
            const SizedBox(height: 16),
            TactileCard(
              semanticLabel: context.t('beranda.use_device_location'),
              color: HudhudPlay.tealSoft.withValues(alpha: 0.45),
              borderColor: HudhudPlay.teal,
              radius: 16,
              padding: const EdgeInsets.all(14),
              onTap: loc.loading ? null : _gps,
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: HudhudPlay.teal,
                      borderRadius: BorderRadius.circular(12)),
                  child: loc.loading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white))
                      : const Icon(Icons.my_location_rounded,
                          color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('beranda.use_device_location'),
                          style: hLabel(16, HudhudPlay.ink)),
                      Text(
                          context.t(loc.loading
                              ? 'beranda.location.detecting'
                              : 'beranda.location.gps_subtitle'),
                          style: hBody(12)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: HudhudPlay.teal,
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('GPS',
                      style: hLabel(11, Colors.white)),
                ),
              ]),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.error_outline_rounded,
                    size: 16, color: HudhudPlay.primary),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(_error!,
                        style: hBody(12, color: HudhudPlay.primary))),
              ]),
            ],
            const SizedBox(height: 20),
            Text(context.t('beranda.location.popular').toUpperCase(),
                style: hLabel(12, HudhudPlay.inkMuted)),
            const SizedBox(height: 10),
            for (final c in _cities) ...[
              Builder(builder: (_) {
                final selected = !loc.isDeviceLocation && loc.name == c.name;
                return TactileCard(
                  semanticLabel: c.name,
                  color: selected ? HudhudPlay.primarySoft : HudhudPlay.surface,
                  borderColor:
                      selected ? HudhudPlay.primaryEdge : HudhudPlay.outline,
                  radius: 16,
                  padding: const EdgeInsets.all(14),
                  onTap: loc.loading ? null : () => _city(c),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: selected
                              ? HudhudPlay.primaryEdge
                              : HudhudPlay.primarySoft,
                          borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.location_city_rounded,
                          size: 22,
                          color:
                              selected ? Colors.white : HudhudPlay.inkMuted),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: hLabel(16, HudhudPlay.ink)),
                          Text('${c.label} • UTC+${c.utc}', style: hBody(12)),
                        ],
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle_rounded,
                          color: HudhudPlay.primaryEdge),
                  ]),
                );
              }),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
