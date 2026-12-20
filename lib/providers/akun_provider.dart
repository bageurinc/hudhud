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

  static const String _phoneKey = 'profile_phone';

  static String get savedPhone => PreferencesService.getString(_phoneKey) ?? '';

  final Ref ref;

  /// Unggah foto ke backend (`POST /profile/photo`, disimpan di R2) dan
  /// kembalikan URL-nya. Backend langsung menyimpan URL itu ke profil.
  Future<String?> _uploadAvatar(File file, String fileName) async {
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
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final data = json['data'];
    return data is Map ? data['photo'] as String? : null;
  }

  Future<bool> simpanProfile({
    required String nama,
    required String phone,
    File? newFile,
    String fileName = '',
  }) async {
    try {
      String photo = '';
      if (newFile != null) {
        final uploaded = await _uploadAvatar(newFile, fileName);
        if (uploaded == null) return false;
        photo = uploaded;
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
          'photo': photo,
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
            'https://nos.wjv-1.neo.id/marbot/assets/app_icon.png',
      );

      PreferencesService.userJson = jsonEncode(updatedUser.toJson());
      // ponytail: UserModel tidak punya field phone, jadi phone disimpan terpisah
      // supaya form edit tetap terisi seperti sebelumnya.
      await PreferencesService.setString(_phoneKey, phone);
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
