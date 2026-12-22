import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geomag/geomag.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/pages/kiblat/kiblat_compass.dart';
import 'package:masjid_app/pages/kiblat/kiblat_math.dart';
import 'package:masjid_app/providers/location_provider.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

/// Arah Kiblat (Stitch "Hudhud - Kiblat"): kompas dengan maskot di tengah,
/// jarum ke Ka'bah, info jarak, dan mode peta.
class KiblatPage extends ConsumerStatefulWidget {
  const KiblatPage({super.key, this.debugHeading, this.debugAccuracy});

  /// Untuk tes/screenshot: arah hadap tetap tanpa sensor.
  final double? debugHeading;
  final double? debugAccuracy;

  @override
  ConsumerState<KiblatPage> createState() => _KiblatPageState();
}

enum _Mode { kompas, peta }

class _KiblatPageState extends ConsumerState<KiblatPage>
    with WidgetsBindingObserver {
  static const double _alignedWithin = 5;
  static const Duration _compassTimeout = Duration(seconds: 4);

  StreamSubscription<CompassEvent>? _compassSub;
  Timer? _timeoutTimer;
  double? _heading;
  double? _accuracy;
  bool _compassMissing = false;
  bool _aligned = false;
  _Mode _mode = _Mode.kompas;

  double? _declLat;
  double? _declLng;
  double _declValue = 0;

  @override
  void initState() {
    super.initState();
    if (widget.debugHeading != null) {
      _heading = widget.debugHeading;
      _accuracy = widget.debugAccuracy ?? 5;
      _aligned =
          shortestAngleDelta(_heading!, _bearing).abs() <= _alignedWithin;
    } else {
      WidgetsBinding.instance.addObserver(this);
      _listenCompass();
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncGpsIfActive());
    }
  }

  @override
  void dispose() {
    if (widget.debugHeading == null) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _compassSub?.cancel();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.debugHeading == null) {
      _syncGpsIfActive();
    }
  }

  Future<void> _syncGpsIfActive() async {
    if (!mounted) return;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled || !mounted) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          !ref.read(locationProvider).hasCoordinates) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        await ref
            .read(locationProvider.notifier)
            .detect(askPermission: false, openSettings: false);
      }
    } catch (_) {
      // Abaikan di environment tanpa plugin lokasi (mis. unit/widget test).
    }
  }

  void _listenCompass() {
    _compassSub?.cancel();
    _timeoutTimer?.cancel();
    final events = FlutterCompass.events;
    if (events == null) {
      _compassMissing = true;
      return;
    }
    _timeoutTimer = Timer(_compassTimeout, () {
      if (mounted && _heading == null) setState(() => _compassMissing = true);
    });
    _compassSub = events.listen(
      (event) {
        final raw = event.heading;
        if (!mounted || raw == null) return;
        // Android memberi utara magnetik dalam -180..180, iOS sudah utara
        // sejati (0..360, atau negatif jika lokasi belum ada); kiblat dihitung
        // dari utara sejati, jadi pembacaan Android dinormalisasi & dikoreksi
        // dengan deklinasi di lokasi pengguna.
        final isAndroid = defaultTargetPlatform == TargetPlatform.android;
        final heading = trueHeadingFrom(
          raw,
          declination: isAndroid ? _declinationFor(_latitude, _longitude) : 0,
          allowNegative: isAndroid,
        );
        if (heading == null) return;
        final smoothed = _heading == null
            ? heading
            : ((_heading! + shortestAngleDelta(_heading!, heading) * 0.35) %
                    360 +
                360) %
                360;
        final aligned =
            shortestAngleDelta(smoothed, _bearing).abs() <= _alignedWithin;
        if (aligned && !_aligned) HapticFeedback.mediumImpact();
        _timeoutTimer?.cancel();
        setState(() {
          _heading = smoothed;
          _accuracy = event.accuracy;
          _aligned = aligned;
          _compassMissing = false;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _compassMissing = true);
      },
    );
  }

  double get _latitude =>
      ref.read(locationProvider).latitude ?? kDefaultLatitude;
  double get _longitude =>
      ref.read(locationProvider).longitude ?? kDefaultLongitude;

  double _declinationFor(double lat, double lng) {
    if (_declLat == lat && _declLng == lng) return _declValue;
    try {
      _declValue = GeoMag().calculate(lat, lng, 0, DateTime.now()).dec;
      _declLat = lat;
      _declLng = lng;
    } catch (_) {
      _declValue = 0;
    }
    return _declValue;
  }

  double get _bearing => qiblaBearing(_latitude, _longitude);

  String _coords(double lat, double lng) =>
      '${lat.abs().toStringAsFixed(2)}°${lat < 0 ? 'S' : 'N'} '
      '${lng.abs().toStringAsFixed(2)}°${lng < 0 ? 'W' : 'E'}';

  (String, Color, Color) get _accuracyPill {
    if (_compassMissing) {
      return (
        i18n('amalan.kompas_tidak_tersedia'),
        HC.tertiaryFixed,
        HC.onTertiaryFixed
      );
    }
    final a = _accuracy;
    if (a == null) {
      return (
        i18n('amalan.membaca_sensor'),
        HC.surfaceHigh,
        HudhudPlay.inkMuted
      );
    }
    if (a < 0 || a > 30) {
      return (
        i18n('amalan.perlu_kalibrasi'),
        HC.errorContainer,
        HC.onErrorContainer
      );
    }
    if (a <= 15) {
      return (
        i18n('amalan.akurasi_tinggi'),
        HC.secondaryFixed,
        HC.onSecondaryFixedVariant
      );
    }
    return (
      i18n('amalan.akurasi_sedang'),
      HC.tertiaryFixed,
      HC.onTertiaryFixed
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SavedLocation>(locationProvider, (_, next) {
      final h = _heading;
      if (h == null) return;
      final nextBearing = qiblaBearing(
        next.latitude ?? kDefaultLatitude,
        next.longitude ?? kDefaultLongitude,
      );
      final aligned =
          shortestAngleDelta(h, nextBearing).abs() <= _alignedWithin;
      if (aligned != _aligned && mounted) {
        setState(() => _aligned = aligned);
      }
    });
    final location = ref.watch(locationProvider);
    final lat = location.latitude ?? kDefaultLatitude;
    final lng = location.longitude ?? kDefaultLongitude;
    final bearing = qiblaBearing(lat, lng);
    final distance = distanceToKaaba(lat, lng);
    final (accText, accBg, accFg) = _accuracyPill;
    final dial = math.min(MediaQuery.sizeOf(context).width - 32, 256.0);

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: i18n('amalan.arah_kiblat'),
              subtitle: i18n('amalan.penunjuk_arah_ka_bah'),
              infoLabel: i18n('amalan.tentang_arah_kiblat'),
              onBack: () => context.pop(),
              onInfo: _showInfo,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      GestureDetector(
                        onTap: location.loading ? null : _detectLocation,
                        child: Container(
                          constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width - 32),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: HudhudPlay.surface,
                            borderRadius: BorderRadius.circular(999),
                            border:
                                Border.all(color: HudhudPlay.outline, width: 2),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              location.loading
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : Icon(Icons.location_on,
                                      size: 17, color: HC.primary),
                              const SizedBox(width: 6),
                              Flexible(
                                  child: Text(
                                '${location.name} • ${_coords(lat, lng)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: hLabel(12, HudhudPlay.ink,
                                    weight: FontWeight.w800, height: 16 / 12),
                              )),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: accBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: accFg.withValues(alpha: .3), width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                  color: accFg, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text(accText,
                                style: hLabel(12, accFg,
                                    weight: FontWeight.w800, height: 16 / 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_mode == _Mode.kompas)
                    Center(
                      child: SizedBox.square(
                        dimension: dial,
                        child: KiblatCompass(
                          qiblaBearing: bearing,
                          heading: _compassMissing ? null : _heading,
                          alignedWithin: _alignedWithin,
                        ),
                      ),
                    )
                  else
                    _map(lat, lng, dial),
                  const SizedBox(height: 16),
                  Center(
                    child: Text('${bearing.round()}°',
                        style: HudhudPlay.text(32,
                            weight: FontWeight.w800,
                            height: 1,
                            letterSpacing: -0.64)),
                  ),
                  const SizedBox(height: 8),
                  Center(child: _statusPill(bearing)),
                  const SizedBox(height: 20),
                  _infoCard(distance),
                  const SizedBox(height: 20),
                  _tipCard(),
                  const SizedBox(height: 20),
                  _modeSwitch(),
                  const SizedBox(height: 20),
                  PlayButton(
                    label: i18n('amalan.kalibrasi'),
                    height: 52,
                    labelSize: 14,
                    fillColor: HC.primaryStrong,
                    edgeColor: HC.primaryEdgeStrong,
                    leading:
                        const Icon(Icons.sync, color: Colors.white, size: 20),
                    onPressed: _calibrate,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill(double bearing) {
    final String text;
    final Color bg;
    final Color fg;
    if (_compassMissing || _heading == null) {
      text = i18n('amalan.arahkan_atas_hp_ke_dari',
          args: {'bearing': '${bearing.round()}'});
      bg = HC.surfaceHigh;
      fg = HudhudPlay.inkMuted;
    } else if (_aligned) {
      text = i18n('amalan.sudah_menghadap_kiblat');
      bg = HC.secondaryFixed;
      fg = HC.onSecondaryFixedVariant;
    } else {
      final delta = shortestAngleDelta(_heading!, bearing);
      text = i18n(delta > 0 ? 'amalan.putar_kanan' : 'amalan.putar_kiri',
          args: {'delta': '${delta.abs().round()}'});
      bg = HC.primaryFixed;
      fg = HC.onPrimaryFixedVariant;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: .4), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: hLabel(14, fg, weight: FontWeight.w800, height: 20 / 14),
            ),
          ),
          if (_aligned && !_compassMissing && _heading != null) ...[
            const SizedBox(width: 6),
            Icon(Icons.check, size: 18, color: fg),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, Color bg, Color fg, Color edge, String text) =>
      Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border(bottom: BorderSide(color: edge, width: 4)),
            ),
            child: Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: HudhudPlay.text(14,
                    color: HudhudPlay.ink,
                    weight: FontWeight.w700,
                    height: 20 / 14)),
          ),
        ],
      );

  Widget _infoCard(double distance) {
    final km = distance
        .round()
        .toString()
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return PlayCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _infoRow(
              Icons.straighten,
              HC.primaryFixed,
              HC.primary,
              HC.primaryFixedDim,
              i18n('amalan.jarak_ke_ka_bah_km', args: {'km': '$km'})),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
                height: 1,
                thickness: 1,
                color: HudhudPlay.outline.withValues(alpha: .6)),
          ),
          _infoRow(Icons.wb_sunny, HC.tertiaryFixed, HC.tertiary,
              HC.tertiaryFixedDim, i18n('amalan.matahari_di_atas_ka_bah')),
        ],
      ),
    );
  }

  Widget _tipCard() => PlayCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HC.primaryFixed.withValues(alpha: .5),
                border: Border.all(color: HudhudPlay.outline, width: 2),
              ),
              child: ClipOval(
                child: Image.asset('assets/img/hudhud/mascot_avatar.png',
                    fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(i18n('amalan.jauhkan_hp_dari_benda_logam'),
                  style: HudhudPlay.text(14,
                      color: HudhudPlay.inkMuted,
                      weight: FontWeight.w600,
                      height: 1.375)),
            ),
          ],
        ),
      );

  Widget _modeSwitch() => PlayCard(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            for (final (mode, icon, label) in [
              (_Mode.kompas, Icons.explore, i18n('amalan.kompas')),
              (_Mode.peta, Icons.map_outlined, i18n('amalan.peta')),
            ]) ...[
              if (mode == _Mode.peta) const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _mode == mode,
                  child: GestureDetector(
                    onTap: () => setState(() => _mode = mode),
                    child: Container(
                      height: 44,
                      decoration: _mode == mode
                          ? BoxDecoration(
                              color: HC.primaryFixed,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                top: BorderSide(
                                    color: HC.primary.withValues(alpha: .4),
                                    width: 2),
                                left: BorderSide(
                                    color: HC.primary.withValues(alpha: .4),
                                    width: 2),
                                right: BorderSide(
                                    color: HC.primary.withValues(alpha: .4),
                                    width: 2),
                                bottom: BorderSide(
                                    color: HC.primary.withValues(alpha: .4),
                                    width: 4),
                              ),
                            )
                          : BoxDecoration(
                              borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon,
                              size: 18,
                              color: _mode == mode
                                  ? HC.onPrimaryFixedVariant
                                  : HudhudPlay.inkMuted),
                          const SizedBox(width: 8),
                          Text(label,
                              style: hLabel(
                                  14,
                                  _mode == mode
                                      ? HC.onPrimaryFixedVariant
                                      : HudhudPlay.inkMuted,
                                  weight: _mode == mode
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  height: 20 / 14)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );

  Widget _map(double lat, double lng, double size) {
    final me = LatLng(lat, lng);
    const kaaba = LatLng(kKaabaLatitude, kKaabaLongitude);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: size,
        decoration: BoxDecoration(
          color: HC.surfaceContainer,
          border: Border.all(color: HudhudPlay.outline, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: FlutterMap(
          key: ValueKey(
              'kiblat_map_${lat.toStringAsFixed(4)}_${lng.toStringAsFixed(4)}'),
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(
                coordinates: [me, kaaba], padding: const EdgeInsets.all(32)),
            backgroundColor: HC.surfaceContainer,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.hudhud.companion',
            ),
            PolylineLayer(polylines: [
              Polyline(
                points: [me, kaaba],
                strokeWidth: 4,
                color: HC.primaryContainer,
                pattern: const StrokePattern.dotted(),
              ),
            ]),
            MarkerLayer(markers: [
              Marker(
                point: me,
                width: 28,
                height: 28,
                child: Container(
                  decoration: BoxDecoration(
                    color: HC.secondaryStrong,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
              Marker(
                point: kaaba,
                width: 32,
                height: 32,
                child: Container(
                  decoration: BoxDecoration(
                    color: HudhudPlay.ink,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: HC.tertiaryFixedDim, width: 3),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _detectLocation() async {
    final error = await ref.read(locationProvider.notifier).detect();
    if (error != null && mounted) showIbadahToast(context, error);
  }

  void _calibrate() {
    setState(() {
      _heading = null;
      _accuracy = null;
      _compassMissing = false;
    });
    _listenCompass();
    _sheet(
      i18n('amalan.kalibrasi_kompas'),
      i18n('amalan.pegang_hp_mendatar_jauhkan_dari'),
    );
  }

  void _showInfo() => _sheet(
        i18n('amalan.tentang_arah_kiblat'),
        i18n('amalan.arah_dihitung_dari_koordinatmu_ke'),
      );

  void _sheet(String title, String body) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: HudhudPlay.background,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: hHeadline(22)),
                const SizedBox(height: 8),
                Text(body, style: hBody(16)),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: PlayButton(
                    label: i18n('amalan.mengerti'),
                    height: 52,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Header Stitch: tombol kembali 3D, judul + subjudul, tombol info 3D.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.infoLabel,
    required this.onBack,
    required this.onInfo,
  });

  final String title;
  final String subtitle;
  final String infoLabel;
  final VoidCallback onBack;
  final VoidCallback onInfo;

  Widget _box(IconData icon, Color color, String label, VoidCallback onTap) {
    final side = BorderSide(color: HudhudPlay.outline, width: 2);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: HudhudPlay.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border(
                top: side,
                left: side,
                right: side,
                bottom: BorderSide(color: HudhudPlay.outline, width: 4)),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: HudhudPlay.background,
          border: Border(
              bottom: BorderSide(
                  color: HudhudPlay.outline.withValues(alpha: 0.6), width: 2)),
        ),
        child: Row(
          children: [
            _box(Icons.arrow_back, HudhudPlay.ink, i18n('common.back'), onBack),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(20,
                          weight: FontWeight.w800,
                          color: HudhudPlay.ink,
                          height: 28 / 20)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HudhudPlay.text(11,
                          weight: FontWeight.w600,
                          color: HudhudPlay.inkMuted,
                          height: 14 / 11)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _box(Icons.info_outline, HC.primary, infoLabel, onInfo),
          ],
        ),
      );
}
