class ApiEndpoints {
  // Base URLs
  // Default: Worker produksi. Untuk dev lokal (wrangler dev), override:
  //   fvm flutter run --dart-define=API_BASE_URL=http://<ip-lokal>:8787/api/v1
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://marbot-api.ginteknologi.workers.dev/api/v1',
  );

  static const String mediaBaseUrl = String.fromEnvironment(
    'MEDIA_BASE_URL',
    defaultValue: 'https://cdn.masjidannimah.id',
  );

  // Auth & Profile
  static const String profile = '/profile';
  static const String authLogin = '/auth/login';
  static const String authRegister = '/auth/register';
  static const String authGoogle = '/auth/google';
  static const String profilePhoto = '/profile/photo';
  static const String fcm = '/fcm';
  static const String fcmSet = '/fcm/set';
  static const String account = '/akun';

  // Jadwal Shalat & Waktu
  static const String waktuSolat = '/waktusolat';

  // Al-Qur'an
  static const String quranSurah = '/quran/surah';
  static const String quranDetail = '/quran/surah'; // + /:id
  static const String quranSearch = '/quran/search'; // ?q=&surah=&page=
  static const String quranRandom = '/quran/random-surah';
  static const String quranJuz = '/quran/juz'; // + /:id — mushaf page images
  static const String mushaf = '/mushaf'; // + /:mode/pages, /:sequence/ayahs

  // Doa & Dzikir
  static const String doaCategory = '/doa/category';
  static const String doaList = '/doa/list'; // + /:category
  static const String doaDetail = '/doa/detail'; // + /:id
  static const String dzikir = '/doa/dzikir';

  // Hadits
  static const String hadits = '/hadits';
  static const String haditsBab = '/hadits/bab'; // + /:namaTabel
  static const String haditsDetail = '/hadits/detail'; // + /:namaTabel
  static const String haditsSearch = '/hadits/search';
  static const String haditsTema = '/hadits/tema'; // + /:id

  // Artikel
  static const String artikel = '/artikel';
  static const String artikelTerbaru = '/artikel/terbaru';
  static const String kisah = '/kisah';

  // Notif & Events
  static const String notif = '/notif';
  static const String event = '/event';
}
