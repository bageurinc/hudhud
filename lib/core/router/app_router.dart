import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:masjid_app/pages/akun/akun_page.dart';
import 'package:masjid_app/pages/akun/edit/edit_akun_page.dart';
import 'package:masjid_app/pages/artikel/artikel_page.dart';
import 'package:masjid_app/pages/artikel/detail/detail_artikel_page.dart';
import 'package:masjid_app/pages/kisah/kisah_page.dart';
import 'package:masjid_app/pages/kisah/kisah_detail_page.dart';
import 'package:masjid_app/pages/auth/auth_page.dart';
import 'package:masjid_app/pages/doa/content/doa_content_page.dart';
import 'package:masjid_app/pages/doa/detail/detail_doa_page.dart';
import 'package:masjid_app/pages/doa/doa_page.dart';
import 'package:masjid_app/pages/pengaturan/pengaturan_umum_page.dart';
import 'package:masjid_app/pages/dzikir/dzikir_sesi_page.dart';
import 'package:masjid_app/pages/doa/doa_harian_page.dart';
import 'package:masjid_app/pages/tasbih/tasbih_page.dart';
import 'package:masjid_app/pages/liga/lencana_page.dart';
import 'package:masjid_app/pages/quran/tafsir/tafsir_page.dart';
import 'package:masjid_app/pages/quran/tersimpan/tersimpan_page.dart';
import 'package:masjid_app/pages/liga/tantangan_page.dart';
import 'package:masjid_app/pages/pengaturan/pengaturan_adzan_page.dart';
import 'package:masjid_app/pages/hadits/bab/hadits_bab_page.dart';
import 'package:masjid_app/pages/hadits/hadits_page.dart';
import 'package:masjid_app/pages/hadits/list/hadits_list_page.dart';
import 'package:masjid_app/pages/hadits/search/hadits_search_page.dart';
import 'package:masjid_app/pages/hadits/tema/hadits_tema_page.dart';
import 'package:masjid_app/pages/home/home_page.dart';
import 'package:masjid_app/pages/jadwal_imsakiah/jadwal_imsakiah_page.dart';
import 'package:masjid_app/pages/masjid_terdekat/cari_masjid_page.dart';
import 'package:masjid_app/pages/kiblat/kiblat_page.dart';
import 'package:masjid_app/pages/notifikasi/detail/detail_notifikasi_page.dart';
import 'package:masjid_app/pages/notifikasi/notifikasi_page.dart';
import 'package:masjid_app/pages/onboarding/onboard_page.dart';
import 'package:masjid_app/pages/quran/baca/baca_surah_page.dart';
import 'package:masjid_app/pages/quran/baca/tilawah_selesai_page.dart';
import 'package:masjid_app/pages/quran/mushaf/mushaf_page.dart';
import 'package:masjid_app/pages/quran/list_ayat/detail/detail_quran_page.dart';
import 'package:masjid_app/pages/quran/list_ayat/list_ayat_quran_page.dart';
import 'package:masjid_app/pages/quran/new_quran/alquran_page.dart';
import 'package:masjid_app/pages/quran/pengaturan/alquran_pengaturan_page.dart';
import 'package:masjid_app/pages/splashscreen/splashscreen_page.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';
import 'package:masjid_app/providers/auth_provider.dart';

class AppRoutes {
  static const String splash = '/splash';
  static const String auth = '/auth';
  static const String home = '/';
  static const String quran = '/quran';
  // Al-Qur'an readers. Query params mirror the legacy GetX routes:
  //   /quran/perayat?id=1&nama_surah=Al-Fatihah&bookmarks=true
  //   /quran/detail/:id?nama_surah=Al-Fatihah
  static const String quranPerAyat = '/quran/perayat';
  static const String quranDetailAyat = '/quran/detail/:id';
  static const String quranPage = '/quran/perpage';
  static const String quranPageMadinah = '/quran/perpage/madinah';
  static const String quranPageTajwid = '/quran/perpage/tajwid';
  static const String quranPengaturan = '/quran/pengaturan';
  // Pembaca Baca Surah gamified: /quran/baca/18?ayat=24
  static const String quranBaca = '/quran/baca/:id';
  static const String quranSelesai = '/quran/selesai';
  static const String doa = '/doa';
  static const String doaDetail = '/doa/:id';
  static const String doaContent = '/doa/:id/:content';
  static const String dzikir = '/dzikir';
  static const String hadits = '/hadits';
  // Tiga level: /hadits → /hadits/bab/:id → /hadits/list/:id
  // Reader menerima scope lewat query param: ?bab= / ?mulai= / ?akhir=
  static const String haditsListRoute = '/hadits/list/:id';
  static const String haditsBab = '/hadits/bab/:id';
  static const String haditsSearch = '/hadits/search';
  static const String haditsTema = '/hadits/tema';
  static const String haditsTemaDetail = '/hadits/tema/:id';
  static const String kiblat = '/kiblat';
  static const String artikel = '/artikel';
  static const String artikelDetail = '/artikel/:id';
  static const String kisah = '/kisah';
  static const String kisahDetail = '/kisah/:id';
  static const String notifikasi = '/notifikasi';
  static const String notifikasiDetail = '/notifikasi/detail/:id';
  static const String onboarding = '/onboard';
  static const String jadwalImsakiah = '/jadwal-imsakiah';
  static const String cariMasjid = '/cari-masjid';
  static const String profile = '/profile';
  static const String profileEdit = '/akun/edit';
  static const String pengaturanUmum = '/pengaturan/umum';
  static const String pengaturanAdzan = '/pengaturan/adzan';
  static const String tasbih = '/tasbih';
  static const String doaKategori = '/doa/kategori';
  static const String lencana = '/liga/lencana';
  static const String tantangan = '/liga/tantangan';
  // Pembaca mushaf teks per halaman: /quran/mushaf?hal=294
  static const String quranMushaf = '/quran/mushaf';
  static const String quranTafsir = '/quran/tafsir/:surah/:ayah';
  static const String tersimpan = '/tersimpan';
}

final routerProvider = Provider<GoRouter>((ref) {
  // Router dibuat sekali saja; perubahan status masuk cukup memicu redirect ulang.
  // Router baru akan mengulang app dari splash dan membuang halaman terbuka.
  final authChanged = ValueNotifier(0);
  // Hanya saat status masuk berubah: refresh karena ganti nama/foto akan
  // bertabrakan dengan pop() Edit Profil dan mengunci layar.
  ref.listen(
      authNotifierProvider.select((a) => (a.isLoading, a.valueOrNull != null)),
      (_, __) => authChanged.value++);
  ref.onDispose(authChanged.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authChanged,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final authState = ref.read(authNotifierProvider);
      final isLoading = authState.isLoading;
      final isAuthenticated = authState.valueOrNull != null;
      final isSplash = state.matchedLocation == AppRoutes.splash;
      final isAuth = state.matchedLocation == AppRoutes.auth;
      final isOnboarding = state.matchedLocation == AppRoutes.onboarding;

      if (isLoading) return null;

      // 1. Splash screen: biarkan SplashscreenPage tampil dulu
      if (isSplash) return null;

      // 2. Jika user baru dan belum menyelesaikan onboarding
      final hasCompletedOnboarding = PreferencesService.onboardingCompleted;
      if (!hasCompletedOnboarding) {
        return isOnboarding ? null : AppRoutes.onboarding;
      }

      // 3. Onboarding sudah selesai: tetap boleh dibuka lagi dari tombol
      //    kembali di halaman Masuk/Daftar, kecuali sudah login.
      if (isOnboarding) {
        return isAuthenticated ? AppRoutes.home : null;
      }

      // 4. Jika belum login dan bukan halaman auth
      if (!isAuthenticated && !isAuth) {
        return AppRoutes.auth;
      }

      // 5. Jika sudah login dan masih di halaman auth
      if (isAuthenticated && isAuth) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashscreenPage(),
      ),
      GoRoute(
        path: AppRoutes.auth,
        builder: (context, state) => AuthPage(
          initialMode: state.uri.queryParameters['mode'] == 'daftar'
              ? AuthMode.daftar
              : AuthMode.masuk,
        ),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.quran,
        builder: (context, state) => AlquranPage(),
      ),
      GoRoute(
        path: AppRoutes.quranBaca,
        builder: (context, state) => BacaSurahPage(
          surah: (int.tryParse(state.pathParameters['id'] ?? '') ?? 1)
              .clamp(1, 114),
          initialAyat:
              int.tryParse(state.uri.queryParameters['ayat'] ?? '') ?? 1,
        ),
      ),
      GoRoute(
        path: AppRoutes.quranSelesai,
        builder: (context, state) => TilawahSelesaiPage(
          args: state.extra is TilawahSelesaiArgs
              ? state.extra as TilawahSelesaiArgs
              : const TilawahSelesaiArgs(pages: 0, newBadges: {}),
        ),
      ),
      GoRoute(
        path: AppRoutes.quranPerAyat,
        builder: (context, state) => const ListAyatQuranPage(),
      ),
      GoRoute(
        path: AppRoutes.quranDetailAyat,
        builder: (context, state) => const DetailAyatQuranPage(),
      ),
      GoRoute(
        path: AppRoutes.quranPageMadinah,
        redirect: (context, state) => '${AppRoutes.quranMushaf}?mode=madinah',
      ),
      GoRoute(
        path: AppRoutes.quranPageTajwid,
        // Hanya satu mushaf: gambar Standar Indonesia di /quran/mushaf.
        redirect: (context, state) => AppRoutes.quranMushaf,
      ),
      GoRoute(
        path: AppRoutes.quranPage,
        redirect: (context, state) => AppRoutes.quranMushaf,
      ),
      GoRoute(
        path: AppRoutes.quranPengaturan,
        builder: (context, state) => const AlquranPengaturanPage(),
      ),
      GoRoute(
        path: AppRoutes.doa,
        builder: (context, state) => const DoaHarianPage(),
      ),
      GoRoute(
        path: AppRoutes.doaKategori,
        builder: (context, state) => const DoaPage(),
      ),
      GoRoute(
        path: AppRoutes.tasbih,
        builder: (context, state) => const TasbihPage(),
      ),
      GoRoute(
        path: AppRoutes.pengaturanAdzan,
        builder: (context, state) => const PengaturanAdzanPage(),
      ),
      GoRoute(
        path: AppRoutes.doaDetail,
        builder: (context, state) => const DetailDoaPage(),
      ),
      GoRoute(
        path: AppRoutes.doaContent,
        builder: (context, state) => const ContentDoaPage(),
      ),
      GoRoute(
        path: AppRoutes.dzikir,
        builder: (context, state) => DzikirSesiPage(
            waktu: state.uri.queryParameters['waktu'] ??
                DzikirSesiPage.defaultWaktu(DateTime.now())),
      ),
      GoRoute(
        path: AppRoutes.hadits,
        builder: (context, state) => HaditsPage(),
      ),
      // v2 — List hadits langsung dengan pagination
      GoRoute(
        path: AppRoutes.haditsListRoute,
        builder: (context, state) => const HaditsListPage(),
      ),
      GoRoute(
        path: AppRoutes.haditsBab,
        builder: (context, state) => const HaditsBabPage(),
      ),
      GoRoute(
        path: AppRoutes.haditsSearch,
        builder: (context, state) => const HaditsSearchPage(),
      ),
      GoRoute(
        path: AppRoutes.haditsTema,
        builder: (context, state) => const HaditsTemaPage(),
      ),
      GoRoute(
        path: AppRoutes.haditsTemaDetail,
        builder: (context, state) => const HaditsTemaPage(),
      ),
      GoRoute(
        path: AppRoutes.kiblat,
        builder: (context, state) => const KiblatPage(),
      ),
      GoRoute(
        path: AppRoutes.cariMasjid,
        builder: (context, state) => const CariMasjidPage(),
      ),
      GoRoute(
        path: AppRoutes.artikel,
        builder: (context, state) => ArtikelPage(),
      ),
      GoRoute(
        path: AppRoutes.artikelDetail,
        builder: (context, state) => DetailArtikelPage(),
      ),
      GoRoute(
        path: AppRoutes.kisah,
        builder: (context, state) => const KisahPage(),
      ),
      GoRoute(
        path: AppRoutes.kisahDetail,
        builder: (context, state) => const KisahDetailPage(),
      ),
      GoRoute(
        path: AppRoutes.notifikasi,
        builder: (context, state) => const NotifikasiPage(),
      ),
      GoRoute(
        path: AppRoutes.notifikasiDetail,
        builder: (context, state) => const DetailNotifikasiPage(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardPage(),
      ),
      GoRoute(
        path: AppRoutes.jadwalImsakiah,
        builder: (context, state) => const JadwalImsakiahPage(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const AkunPage(),
      ),
      GoRoute(
        path: AppRoutes.pengaturanUmum,
        builder: (context, state) => const PengaturanUmumPage(),
      ),
      GoRoute(
        path: AppRoutes.profileEdit,
        builder: (context, state) => const EditAkunPage(),
      ),
      GoRoute(
        path: AppRoutes.lencana,
        builder: (context, state) =>
            LencanaPage(initialId: state.uri.queryParameters['id']),
      ),
      GoRoute(
        path: AppRoutes.quranMushaf,
        // Mushaf bergambar, tampilan Stitch: ?mode=madinah untuk Mushaf Madinah,
        // tanpa mode = Mushaf Standar Indonesia.
        builder: (context, state) => MushafStandarPage(
          initialPage: int.tryParse(state.uri.queryParameters['hal'] ?? ''),
          edition: MushafEdition.parse(state.uri.queryParameters['mode']),
        ),
      ),
      GoRoute(
        path: AppRoutes.quranTafsir,
        builder: (context, state) => TafsirPage(
          surah: int.tryParse(state.pathParameters['surah'] ?? '') ?? 1,
          ayat: int.tryParse(state.pathParameters['ayah'] ?? '') ?? 1,
        ),
      ),
      GoRoute(
        path: AppRoutes.tersimpan,
        builder: (context, state) =>
            TersimpanPage(initialTab: state.uri.queryParameters['tab']),
      ),
      GoRoute(
        path: AppRoutes.tantangan,
        builder: (context, state) => const TantanganPage(),
      ),
    ],
  );
});
