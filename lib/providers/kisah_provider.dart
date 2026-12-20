import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:masjid_app/core/network/api_client.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/models/kisah_model.dart';
import 'package:masjid_app/providers/api_providers.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class KisahRepository {
  const KisahRepository(this.api);
  final ApiClient api;

  Future<List<KisahKategori>> categories() async {
    final result = await api.get<List<KisahKategori>>(
      '${ApiEndpoints.kisah}/kategori',
      fromJson: (json) => (json as List)
          .map((item) =>
              KisahKategori.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
    );
    return result.data ?? [];
  }

  Future<List<KisahModel>> list({String? category, required int page}) async {
    final result = await api.get<List<KisahModel>>(
      ApiEndpoints.kisah,
      queryParameters: {
        'page': page,
        'limit': 10,
        if (category != null) 'kategori': category
      },
      fromJson: (json) => (json as List)
          .map((item) =>
              KisahModel.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
    );
    return result.data ?? [];
  }

  Future<KisahModel> detail(int id) async {
    final result = await api.get<KisahModel>(
      '${ApiEndpoints.kisah}/$id',
      fromJson: (json) =>
          KisahModel.fromJson(Map<String, dynamic>.from(json as Map)),
    );
    if (result.data == null)
      throw StateError(i18n('hadits.kisah_tidak_ditemukan'));
    return result.data!;
  }
}

final kisahRepositoryProvider = Provider<KisahRepository>(
  (ref) => KisahRepository(ref.watch(apiClientProvider)),
);

final kisahDetailProvider = FutureProvider.family<KisahModel, int>(
  (ref, id) => ref.watch(kisahRepositoryProvider).detail(id),
);
