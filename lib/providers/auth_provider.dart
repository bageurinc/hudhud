import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  /// OAuth client ID tipe "Web application" yang dipakai Firebase Auth (client type 3 di google-services.json),
  /// dipakai sebagai serverClientId Google Sign-In (Firebase memeriksanya, Worker memeriksa token Firebase).
  /// Isi lewat `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '62219716035-t4cm1smfh8usdbtbm2vliupp0jcgplsf.apps.googleusercontent.com',
  );

  /// Masuk dengan Google lewat Firebase Auth: Firebase ID token diverifikasi backend (POST /auth/firebase),
  /// yang membalas `{ user, token }` seperti login email.
  Future<void> loginGoogle() async {
    state = const AsyncValue.loading();
    try {
      if (googleServerClientId.isEmpty) {
        throw ServerException(
            message: i18n('lainnya.masuk_dengan_google_belum_tersedia'));
      }
      UserCredential cred;
      try {
        final google = GoogleSignIn.instance;
        await google.initialize(serverClientId: googleServerClientId);
        final account = await google.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw ServerException(
              message: i18n('lainnya.google_tidak_memberikan_token_silakan'));
        }
        cred = await FirebaseAuth.instance.signInWithCredential(
            GoogleAuthProvider.credential(idToken: idToken));
      } on GoogleSignInException {
        // Credential Manager menolak (mis. "[16] Account reauth failed" pada build Play): masuk lewat
        // alur browser Firebase, yang tidak bergantung pada SHA-1/OAuth client Android.
        cred = await FirebaseAuth.instance
            .signInWithProvider(GoogleAuthProvider());
      }
      final firebaseToken = await cred.user?.getIdToken();
      if (firebaseToken == null) {
        throw ServerException(
            message: i18n('lainnya.google_tidak_memberikan_token_silakan'));
      }
      await _backendAuth(ApiEndpoints.authFirebase, {'id_token': firebaseToken});
    } on GoogleSignInException catch (e, stack) {
      // Android juga melapor "canceled" saat Google menolak konfigurasi (SHA-1/client), jadi selalu tampilkan pesan.
      state = AsyncValue.error(
          ServerException(
              message:
                  '${i18n('lainnya.login_google_dibatalkan')} (google: ${e.code.name}${e.description == null ? '' : ' - ${e.description}'})'),
          stack);
    } on FirebaseAuthException catch (e, stack) {
      state = AsyncValue.error(_withCode('firebase', e.code), stack);
    } catch (e, stack) {
      state = AsyncValue.error(e is AppException ? e : _withCode('app', e.runtimeType.toString()), stack);
    }
  }

  /// Pesan umum + kode singkat, supaya laporan "belum berhasil" bisa didiagnosis.
  ServerException _withCode(String source, String code) => ServerException(
      message:
          '${i18n('lainnya.belum_berhasil_periksa_koneksi_lalu')} ($source: $code)');

  Future<void> _backendAuth(String path, Map<String, dynamic> body) async {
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
      await FirebaseAuth.instance.signOut();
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
