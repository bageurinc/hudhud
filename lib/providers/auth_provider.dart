import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:masjid_app/core/network/api_endpoints.dart';
import 'package:masjid_app/core/network/app_exception.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/models/user_model.dart';
import 'package:masjid_app/providers/api_providers.dart';
import 'package:masjid_app/core/i18n/i18n.dart';

class AuthNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final Ref ref;

  AuthNotifier(this.ref) : super(const AsyncValue.loading()) {
    checkAuthStatus();
  }

  void checkAuthStatus() {
    try {
      final isLogin = PreferencesService.isLogin;
      final userJson = PreferencesService.userJson;
      if (isLogin && userJson != null) {
        final Map<String, dynamic> map = jsonDecode(userJson);
        state = AsyncValue.data(UserModel.fromJson(map));
      } else {
        state = const AsyncValue.data(null);
      }
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// OAuth client ID tipe "Web application" di Google Cloud, dipakai sebagai
  /// `aud` ID token dan harus ada di `GOOGLE_CLIENT_IDS` Worker.
  /// Isi lewat `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '62219716035-0bo97vji7iftq1hp0a6b0sohhpivchrn.apps.googleusercontent.com',
  );

  /// Masuk dengan Google: ID token diverifikasi backend (POST /auth/google),
  /// yang membalas `{ user, token }` seperti login email.
  Future<void> loginGoogle() async {
    state = const AsyncValue.loading();
    try {
      if (googleServerClientId.isEmpty) {
        throw ServerException(
            message: i18n('lainnya.masuk_dengan_google_belum_tersedia'));
      }
      final google = GoogleSignIn.instance;
      await google.initialize(serverClientId: googleServerClientId);
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw ServerException(
            message: i18n('lainnya.google_tidak_memberikan_token_silakan'));
      }
      await _emailAuth(ApiEndpoints.authGoogle, {'id_token': idToken});
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Masuk dengan email + kata sandi (POST /auth/login).
  Future<void> loginEmail({required String email, required String password}) =>
      _emailAuth(ApiEndpoints.authLogin, {
        'email': email.trim(),
        'password': password,
      });

  /// Daftar akun baru dengan email + kata sandi (POST /auth/register).
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  }) =>
      _emailAuth(ApiEndpoints.authRegister, {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      });

  Future<void> _emailAuth(String path, Map<String, dynamic> body) async {
    state = const AsyncValue.loading();
    try {
      final response =
          await ref.read(apiClientProvider).post<Map<String, dynamic>>(
                path,
                data: body,
                fromJson: (json) => Map<String, dynamic>.from(json as Map),
              );
      final data = response.data;
      final userJson = data?['user'];
      if (!response.success || userJson is! Map) {
        throw ServerException(
            message: response.message.isNotEmpty
                ? response.message
                : i18n('lainnya.belum_berhasil_silakan_coba_lagi'));
      }
      final user = UserModel.fromJson(Map<String, dynamic>.from(userJson));
      PreferencesService.token = data?['token'] as String?;
      PreferencesService.isLogin = true;
      PreferencesService.userJson = jsonEncode(user.toJson());
      state = AsyncValue.data(user);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> loginGuest() async {
    state = const AsyncValue.loading();
    try {
      final guest = UserModel(
        id: 0,
        name: i18n('lainnya.tamu'),
        email: 'guest@hudhud.app',
        photo: '',
      );
      PreferencesService.isLogin = true;
      PreferencesService.userJson = jsonEncode(guest.toJson());
      state = AsyncValue.data(guest);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> logout() async {
    await PreferencesService.clearAuth();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    state = const AsyncValue.data(null);
  }
}

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<UserModel?>>((ref) {
  return AuthNotifier(ref);
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  final authState = ref.watch(authNotifierProvider);
  return authState.maybeWhen(
    data: (user) => user != null,
    orElse: () => false,
  );
});
