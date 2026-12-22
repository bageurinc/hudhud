import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/models/nearby_masjid_model.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class NearbyMasjidService {
  final Dio _dio;

  NearbyMasjidService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 25),
              ),
            );

  /// Mengambil masjid di sekitar koordinat lewat Worker (`/masjid/nearby`),
  /// yang meneruskan ke Overpass (OpenStreetMap) dan menyimpannya di cache.
  Future<List<NearbyMasjid>> fetchNearbyMasjids({
    required double latitude,
    required double longitude,
    int radiusInMeters = 3000,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _dio.get(
        '${ApiEndpoints.baseUrl}/masjid/nearby',
        queryParameters: {
          'lat': latitude,
          'lng': longitude,
          'radius': radiusInMeters,
        },
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data is Map
          ? e.response?.data['message']
          : i18n('amalan.gagal_mengambil_data_masjid_dari'));
    }
    final elements = (response.data is Map ? response.data['data'] : null)
            as List<dynamic>? ??
        const [];
    final List<NearbyMasjid> masjids = [];

    for (final e in elements) {
      final lat = (e['lat'] as num).toDouble();
      final lon = (e['lon'] as num).toDouble();
      final distance =
          Geolocator.distanceBetween(latitude, longitude, lat, lon);
      if (distance > radiusInMeters) continue;
      final name = (e['name'] as String?)?.trim() ?? '';
      masjids.add(NearbyMasjid(
        id: e['id'].toString(),
        name: name.isEmpty ? i18n('amalan.masjid_mushola') : name,
        latitude: lat,
        longitude: lon,
        distanceInMeters: distance,
        address: e['address'] as String?,
      ));
    }

    // Urutkan dari yang paling dekat
    masjids.sort((a, b) => a.distanceInMeters.compareTo(b.distanceInMeters));

    return masjids;
  }
}
