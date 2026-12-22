import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/core/utils/map_launcher_helper.dart';
import 'package:masjid_app/models/nearby_masjid_model.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/pages/ibadah/ibadah_page.dart' show shortRemaining;
import 'package:masjid_app/providers/daily_progress_provider.dart';
import 'package:masjid_app/providers/jadwal_shalat_provider.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/providers/nearby_masjid_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Masjid Terdekat (Stitch "Hudhud - Masjid Terdekat"): peta dengan pin
/// masjid, chip radius, lembar daftar dengan kartu masjid terpilih.
class CariMasjidPage extends ConsumerStatefulWidget {
  const CariMasjidPage({super.key, this.showTiles = true});

  /// Matikan ubin peta (tes/screenshot tanpa internet).
  final bool showTiles;

  @override
  ConsumerState<CariMasjidPage> createState() => _CariMasjidPageState();
}

class _CariMasjidPageState extends ConsumerState<CariMasjidPage> {
  final _map = MapController();
  final _search = TextEditingController();
  String? _selectedId;

  static const _checkInXp = 15;
  static const _checkInRadius = 150.0;
  static const _radii = [(1000, '1 km'), (3000, '3 km'), (5000, '5 km')];

  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _select(NearbyMasjid m) {
    setState(() => _selectedId = m.id);
    try {
      _map.move(LatLng(m.latitude, m.longitude), 16);
    } catch (_) {}
  }

  Future<void> _locate() async {
    final error = await ref.read(locationProvider.notifier).detect();
    if (!mounted) return;
    if (error != null) {
      showIbadahToast(context, error);
      return;
    }
    final l = ref.read(locationProvider);
    if (l.latitude != null) {
      try {
        _map.move(LatLng(l.latitude!, l.longitude!), 15);
      } catch (_) {}
    }
    ref.invalidate(nearbyMasjidsProvider);
  }

  void _checkIn(NearbyMasjid m) {
    if (m.distanceInMeters > _checkInRadius) {
      showIbadahToast(
          context,
          i18n('amalan.check_in_bisa_dilakukan_saat',
              args: {'_checkInRadius': '${_checkInRadius.round()}'}));
      return;
    }
    final ok = ref
        .read(dailyProgressProvider.notifier)
        .rewardOnce('checkin_${m.id}', _checkInXp);
    HapticFeedback.mediumImpact();
    showIbadahToast(
        context,
        ok
            ? i18n('amalan.check_in_di_xp',
                args: {'m': '${m.name}', '_checkInXp': '$_checkInXp'})
            : i18n('amalan.kamu_sudah_check_in_di'));
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);
    final radius = ref.watch(searchRadiusProvider);
    final async = ref.watch(nearbyMasjidsProvider);
    final center = LatLng(location.latitude ?? kDefaultLatitude,
        location.longitude ?? kDefaultLongitude);
    final all = async.valueOrNull ?? const <NearbyMasjid>[];
    final q = _search.text.trim().toLowerCase();
    final masjids = q.isEmpty
        ? all
        : all.where((m) => m.name.toLowerCase().contains(q)).toList();
    final selected = masjids.isEmpty
        ? null
        : masjids.firstWhere((m) => m.id == _selectedId,
            orElse: () => masjids.first);
    final mapHeight = MediaQuery.sizeOf(context).height * 0.42;

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: mapHeight + 40,
            child: _mapView(center, masjids, selected),
          ),
          Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      PlayButton.circle(
                        icon: Icon(Icons.arrow_back,
                            color: HudhudPlay.ink, size: 24),
                        onPressed: () => Navigator.of(context).maybePop(),
                        height: 48,
                        semanticLabel: i18n('amalan.kembali'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _searchField()),
                    ],
                  ),
                ),
              )),
          Positioned(
            right: 20,
            top: mapHeight - 76,
            child: PlayButton.circle(
              icon: location.loading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.my_location, color: HC.primary, size: 26),
              onPressed: location.loading ? null : _locate,
              height: 48,
              semanticLabel: i18n('amalan.pakai_lokasi_saya'),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: mapHeight - 16,
            child: SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _chip(i18n('amalan.terdekat'), radius == 3000 && q.isEmpty,
                      () {
                    _search.clear();
                    ref.read(searchRadiusProvider.notifier).state = 3000;
                    setState(() => _selectedId = null);
                  }),
                  for (final (r, label) in _radii)
                    if (r != 3000)
                      _chip(i18n('amalan.radius', args: {'label': '$label'}),
                          radius == r, () {
                        ref.read(searchRadiusProvider.notifier).state = r;
                        setState(() => _selectedId = null);
                      }),
                ],
              ),
            ),
          ),
          Positioned.fill(
            top: mapHeight + 40,
            child: _sheet(async, masjids, selected, radius),
          ),
        ],
      ),
    );
  }

  Widget _searchField() => Container(
        height: 44,
        decoration: BoxDecoration(
          color: HudhudPlay.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: HudhudPlay.outline, width: 2),
          boxShadow: [
            BoxShadow(color: HudhudPlay.outline, offset: Offset(0, 3))
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(Icons.search, size: 22, color: HudhudPlay.ink),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() => _selectedId = null),
                style: hBody(14, color: HudhudPlay.ink),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  // Matikan kotak bawaan tema input agar tidak bersarang.
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: i18n('amalan.cari_masjid_atau_mushola'),
                  hintMaxLines: 1,
                  hintStyle: hBody(14, color: HudhudPlay.inkMuted)
                      .copyWith(overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      );

  Widget _chip(String label, bool on, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.only(bottom: 3),
            decoration: BoxDecoration(
              color: on ? HC.primary : HudhudPlay.outline,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? HC.primaryContainer : HudhudPlay.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: on ? HC.primaryContainer : HudhudPlay.outline,
                    width: 2),
              ),
              child: Text(label,
                  style: hLabel(14, on ? Colors.white : HudhudPlay.ink,
                      weight: FontWeight.w800)),
            ),
          ),
        ),
      );

  Widget _mosquePin({required bool big}) {
    final size = big ? 52.0 : 36.0;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(color: HC.primaryStrong, shape: BoxShape.circle),
      child: Container(
        decoration: BoxDecoration(
          color: HC.primaryContainer,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: big ? 3 : 2),
        ),
        child: Icon(Icons.mosque_outlined,
            color: Colors.white, size: big ? 26 : 18),
      ),
    );
  }

  Widget _mapView(
      LatLng center, List<NearbyMasjid> masjids, NearbyMasjid? selected) {
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 15,
        backgroundColor: HC.surfaceContainer,
      ),
      children: [
        if (widget.showTiles)
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'app.hudhud.companion',
          ),
        MarkerLayer(markers: [
          for (final m in masjids)
            if (m.id != selected?.id)
              Marker(
                point: LatLng(m.latitude, m.longitude),
                width: 40,
                height: 40,
                child: GestureDetector(
                    onTap: () => _select(m), child: _mosquePin(big: false)),
              ),
          if (selected != null)
            Marker(
              point: LatLng(selected.latitude, selected.longitude),
              width: 200,
              height: 104,
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: HudhudPlay.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: HC.primary, width: 2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: HC.primaryStrong, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(selected.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: hLabel(14, HC.primary)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _mosquePin(big: true),
                ],
              ),
            ),
          Marker(
            point: center,
            width: 40,
            height: 40,
            child: Container(
              decoration: BoxDecoration(
                  color: HC.secondaryFixedDim, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: HC.secondaryStrong,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ),
        ]),
      ],
    );
  }

  Widget _sheet(AsyncValue<List<NearbyMasjid>> async, List<NearbyMasjid> list,
      NearbyMasjid? selected, int radius) {
    final next = ref.watch(prayerCountdownProvider).valueOrNull;
    final radiusLabel = radius >= 1000 ? '${radius ~/ 1000} km' : '$radius m';
    return Container(
      decoration: BoxDecoration(
        color: HudhudPlay.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.fromBorderSide(
            BorderSide(color: HudhudPlay.outline, width: 2)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Center(
            child: Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                  color: HudhudPlay.outline,
                  borderRadius: BorderRadius.circular(999)),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                    async.isLoading
                        ? i18n('amalan.mencari_masjid')
                        : i18n('amalan.masjid_dalam', args: {
                            'listCount': '${list.length}',
                            'radiusLabel': '$radiusLabel'
                          }),
                    style: hHeadline(18)),
              ),
              HPill(
                text: async.isLoading
                    ? i18n('amalan.memuat')
                    : i18n('amalan.aktif'),
                bg: HC.secondaryContainer,
                fg: HC.onSecondaryFixedVariant,
                size: 14,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (async.isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (async.hasError)
            _empty(i18n('amalan.gagal_memuat_masjid_periksa_koneksi'))
          else if (list.isEmpty)
            _empty(i18n('amalan.belum_ada_masjid_di_radius'))
          else ...[
            _selectedCard(selected!, next),
            const SizedBox(height: 16),
            for (final m in list)
              if (m.id != selected.id)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _row(m),
                ),
          ],
        ],
      ),
    );
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Text(text, textAlign: TextAlign.center, style: hBody(16)),
            const SizedBox(height: 16),
            PlayButton(
              label: i18n('amalan.coba_lagi_2'),
              height: 48,
              onPressed: () => ref.invalidate(nearbyMasjidsProvider),
            ),
          ],
        ),
      );

  Widget _selectedCard(NearbyMasjid m, NextShalatInfo? next) {
    final walk = (m.distanceInMeters / 75).ceil().clamp(1, 999);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: HC.surfaceLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HC.primaryContainer, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: HudhudPlay.outline, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset('assets/img/masjid.png', fit: BoxFit.cover),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: hHeadline(18)),
                    const SizedBox(height: 2),
                    Text(
                        i18n('amalan.menit_jalan_kaki', args: {
                          'formattedDistance': '${m.formattedDistance}',
                          'walk': '$walk'
                        }),
                        style: hBody(14)),
                  ],
                ),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 14),
            HPill(
              text:
                  '${next.nextShalat.label} ${next.nextShalat.waktu} • ${shortRemaining(next.timeRemaining)}',
              icon: Icons.schedule,
              bg: HC.tertiaryFixed,
              fg: HC.onTertiaryFixed,
              border: HC.tertiaryFixedDim,
              size: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
          ],
          if (m.address != null && m.address!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(m.address!,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: hBody(14)),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: PlayButton(
                  label: i18n('amalan.rute'),
                  height: 48,
                  labelSize: 14,
                  padding: 10,
                  gap: 6,
                  leading: const Icon(Icons.directions_outlined,
                      color: Colors.white, size: 20),
                  onPressed: () => MapLauncherHelper.openMapDirection(
                    destinationLat: m.latitude,
                    destinationLng: m.longitude,
                    destinationName: m.name,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PlayButton(
                  label: i18n('amalan.check_in_xp',
                      args: {'_checkInXp': '$_checkInXp'}),
                  uppercase: false,
                  variant: PlayButtonVariant.secondary,
                  height: 48,
                  labelSize: 14,
                  padding: 10,
                  gap: 6,
                  edgeColor: HC.secondaryStrong,
                  foregroundColor: HC.secondary,
                  onPressed: () => _checkIn(m),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(NearbyMasjid m) => TactileCard(
        onTap: () => _select(m),
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        semanticLabel: m.name,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: HC.surfaceLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: Icon(Icons.mosque_outlined, color: HC.primary, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hLabel(16, HudhudPlay.ink,
                          weight: FontWeight.w800, height: 1.3)),
                  Text(m.formattedDistance, style: hBody(14)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            HPill(
              text: i18n('amalan.menit_singkat', args: {'n': '${(m.distanceInMeters / 75).ceil()}'}),
              icon: Icons.directions_walk,
              bg: HC.tertiaryFixed,
              fg: HC.onTertiaryFixed,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            ),
          ],
        ),
      );
}
