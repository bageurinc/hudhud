import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/user_model.dart';
import 'package:masjid_app/providers/auth_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Info versi aplikasi

final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  } catch (e) {
    return '0.0.0';
  }
});

/// Simpan profile (update nama/phone/photo + unggah avatar lewat backend).
/// ponytail: PUT dipakai via http langsung karena ApiClient (core) hanya punya get/post.
class AkunRepository {
  AkunRepository(this.ref);

  // Per akun, supaya nomor HP tidak muncul di akun lain pada perangkat ini.
  static String _phoneKey(int userId) => 'profile_phone_$userId';

  static String savedPhone(int userId) =>
      PreferencesService.getString(_phoneKey(userId)) ?? '';

  final Ref ref;

  /// Unggah foto ke backend (`POST /profile/photo`, disimpan di R2). Backend
  /// langsung menyimpan URL-nya ke profil.
  Future<bool> _uploadAvatar(File file, String fileName) async {
    final bytes = await file.readAsBytes();
    final lower = fileName.toLowerCase();
    final type = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
    final response = await http.post(
      Uri.parse('${ApiEndpoints.baseUrl}${ApiEndpoints.profilePhoto}'),
      headers: <String, String>{
        'Authorization': 'Bearer ${PreferencesService.token}',
        'Content-Type': type,
      },
      body: bytes,
    );
    return response.statusCode == 200;
  }

  Future<bool> simpanProfile({
    required String nama,
    required String phone,
    File? newFile,
    String fileName = '',
  }) async {
    try {
      // Unggahan sudah menyimpan foto ke profil; PUT tanpa `photo`
      // mempertahankannya dan membalas URL terbaru.
      if (newFile != null && !await _uploadAvatar(newFile, fileName)) {
        return false;
      }

      final currentUser = ref.read(authNotifierProvider).valueOrNull;
      final response = await http.put(
        Uri.parse(
          '${ApiEndpoints.baseUrl}${ApiEndpoints.profile}/${currentUser?.id ?? ''}',
        ),
        headers: <String, String>{
          'Authorization': 'Bearer ${PreferencesService.token}',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          'nama': nama,
          'phone': phone,
        }),
      );

      if (response.statusCode != 200) return false;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final data = json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : <String, dynamic>{};

      final updatedUser = UserModel(
        id: (data['id'] as num?)?.toInt() ?? currentUser?.id ?? 0,
        name: data['nama'] as String? ?? nama,
        email: data['email'] as String? ?? currentUser?.email ?? '',
        photo: data['photo'] as String? ??
            currentUser?.photo ??
            'https://hud2.bageur-inc.workers.dev/media/assets/app_icon.png',
      );

      PreferencesService.userJson = jsonEncode(updatedUser.toJson());
      // ponytail: UserModel tidak punya field phone, jadi phone disimpan terpisah
      // supaya form edit tetap terisi seperti sebelumnya.
      await PreferencesService.setString(_phoneKey(updatedUser.id), phone);
      ref.read(authNotifierProvider.notifier).checkAuthStatus();
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('<<error simpanProfile>>');
        debugPrint(e.toString());
      }
      return false;
    }
  }
}

final akunRepositoryProvider =
    Provider<AkunRepository>((ref) => AkunRepository(ref));
