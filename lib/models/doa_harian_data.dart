import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:masjid_app/core/storage/preferences_service.dart';

/// Kategori chip di layar Doa Harian.
enum DoaHarianKategori {
  semua('Semua', Icons.apps),
  pagiPetang('Pagi & Petang', Icons.wb_twilight),
  makan('Makan', Icons.restaurant),
  rumah('Rumah', Icons.home_outlined),
  masjid('Masjid', Icons.mosque_outlined),
  perjalanan('Perjalanan', Icons.directions_car_outlined),
  keluarga('Keluarga', Icons.favorite_border);

  const DoaHarianKategori(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Doa harian pendek. Sumber utama: backend (`GET /doa/harian`, D1, sudah sesuai bahasa aktif);
/// daftar bawaan di bawah hanya cadangan Indonesia bila belum pernah berhasil memuat dan offline.
class DoaHarian {
  const DoaHarian({
    required this.id,
    required this.judul,
    required this.arab,
    required this.latin,
    required this.arti,
    required this.sumber,
    required this.kategori,
    required this.icon,
    required this.tone,
  });

  /// `slug` dari server (mis. `bangun_tidur`); dipakai bookmark dan hafalan.
  final String id;
  final String judul;
  final String arab;
  final String latin;
  final String arti;
  final String sumber;
  final DoaHarianKategori kategori;
  final IconData icon;

  /// 0 teal, 1 emas, 2 terakota.
  final int tone;

  factory DoaHarian.fromMap(Map<String, dynamic> m) => DoaHarian(
        id: m['slug'] as String? ?? '',
        judul: m['judul'] as String? ?? '',
        arab: m['arab'] as String? ?? '',
        latin: m['latin'] as String? ?? '',
        arti: m['arti'] as String? ?? '',
        sumber: m['sumber'] as String? ?? '',
        kategori: DoaHarianKategori.values.firstWhere(
            (k) => k.name == m['kategori'],
            orElse: () => DoaHarianKategori.semua),
        icon: _icons[m['icon']] ?? Icons.menu_book_outlined,
        tone: (m['tone'] as num?)?.toInt() ?? 0,
      );

  static const _icons = <String, IconData>{
    'auto_awesome_outlined': Icons.auto_awesome_outlined,
    'bedtime_outlined': Icons.bedtime_outlined,
    'checkroom': Icons.checkroom,
    'directions_car_outlined': Icons.directions_car_outlined,
    'door_front_door_outlined': Icons.door_front_door_outlined,
    'family_restroom': Icons.family_restroom,
    'favorite_border': Icons.favorite_border,
    'home_outlined': Icons.home_outlined,
    'light_mode_outlined': Icons.light_mode_outlined,
    'local_dining_outlined': Icons.local_dining_outlined,
    'logout': Icons.logout,
    'meeting_room_outlined': Icons.meeting_room_outlined,
    'mosque_outlined': Icons.mosque_outlined,
    'restaurant': Icons.restaurant,
    'restaurant_menu': Icons.restaurant_menu,
    'school_outlined': Icons.school_outlined,
    'umbrella_outlined': Icons.umbrella_outlined,
    'water_drop_outlined': Icons.water_drop_outlined,
    'wb_sunny_outlined': Icons.wb_sunny_outlined,
    'wb_twilight': Icons.wb_twilight,
  };
}

class DoaHarianData {
  DoaHarianData._();

  static List<DoaHarian>? _remote;

  /// Diisi `doaHarianProvider` setelah memuat dari backend (atau cache terakhir).
  static void setRemote(List<DoaHarian>? list) =>
      _remote = (list == null || list.isEmpty) ? null : list;

  static List<DoaHarian> get all => _remote ?? _fallback;

  static const _fallback = <DoaHarian>[
    DoaHarian(
      id: 'bangun_tidur',
      judul: 'Doa Bangun Tidur',
      arab:
          'اَلْحَمْدُ لِلّٰهِ الَّذِيْ أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُوْرُ',
      latin: 'Alḥamdulillāhilladzī aḥyānā ba‘da mā amātanā wa ilaihin-nusyūr',
      arti:
          'Segala puji bagi Allah yang telah menghidupkan kami setelah mematikan kami, dan kepada-Nya kami dibangkitkan.',
      sumber: 'HR. Bukhari',
      kategori: DoaHarianKategori.pagiPetang,
      icon: Icons.light_mode_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'masuk_masjid',
      judul: 'Doa Masuk Masjid',
      arab: 'اَللّٰهُمَّ افْتَحْ لِيْ أَبْوَابَ رَحْمَتِكَ',
      latin: 'Allāhummaftaḥ lī abwāba raḥmatik',
      arti: 'Ya Allah, bukakanlah untukku pintu-pintu rahmat-Mu.',
      sumber: 'HR. Muslim',
      kategori: DoaHarianKategori.masjid,
      icon: Icons.mosque_outlined,
      tone: 1,
    ),
    DoaHarian(
      id: 'keluar_rumah',
      judul: 'Doa Keluar Rumah',
      arab:
          'بِسْمِ اللّٰهِ تَوَكَّلْتُ عَلَى اللّٰهِ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللّٰهِ',
      latin:
          'Bismillāhi tawakkaltu ‘alallāh, lā ḥaula wa lā quwwata illā billāh',
      arti:
          'Dengan nama Allah, aku bertawakal kepada Allah. Tiada daya dan kekuatan kecuali dengan pertolongan Allah.',
      sumber: 'HR. Abu Dawud & Tirmidzi',
      kategori: DoaHarianKategori.rumah,
      icon: Icons.door_front_door_outlined,
      tone: 2,
    ),
    DoaHarian(
      id: 'naik_kendaraan',
      judul: 'Doa Naik Kendaraan',
      arab:
          'سُبْحَانَ الَّذِيْ سَخَّرَ لَنَا هٰذَا وَمَا كُنَّا لَهُ مُقْرِنِيْنَ وَإِنَّا إِلٰى رَبِّنَا لَمُنْقَلِبُوْنَ',
      latin:
          'Subḥānalladzī sakhkhara lanā hādzā wa mā kunnā lahū muqrinīn, wa innā ilā rabbinā lamunqalibūn',
      arti:
          'Maha Suci Allah yang telah menundukkan kendaraan ini untuk kami, padahal sebelumnya kami tidak mampu menguasainya, dan sesungguhnya kami akan kembali kepada Tuhan kami.',
      sumber: 'QS. Az-Zukhruf: 13–14',
      kategori: DoaHarianKategori.perjalanan,
      icon: Icons.directions_car_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'orang_tua',
      judul: 'Doa untuk Orang Tua',
      arab:
          'رَبِّ اغْفِرْ لِيْ وَلِوَالِدَيَّ وَارْحَمْهُمَا كَمَا رَبَّيَانِيْ صَغِيْرًا',
      latin: 'Rabbighfirlī wa liwālidayya warḥamhumā kamā rabbayānī ṣaghīrā',
      arti:
          'Ya Tuhanku, ampunilah aku dan kedua orang tuaku, dan sayangilah mereka sebagaimana mereka menyayangiku di waktu kecil.',
      sumber: 'QS. Al-Isra: 24 & Nuh: 28',
      kategori: DoaHarianKategori.keluarga,
      icon: Icons.favorite_border,
      tone: 2,
    ),
    DoaHarian(
      id: 'sebelum_makan',
      judul: 'Doa Sebelum Makan',
      arab: 'بِسْمِ اللّٰهِ',
      latin: 'Bismillāh',
      arti: '"Dengan nama Allah."',
      sumber: 'HR. Bukhari & Muslim',
      kategori: DoaHarianKategori.makan,
      icon: Icons.restaurant,
      tone: 1,
    ),
    DoaHarian(
      id: 'lupa_doa_makan',
      judul: 'Doa Lupa Baca Bismillah',
      arab: 'بِسْمِ اللّٰهِ أَوَّلَهُ وَآخِرَهُ',
      latin: 'Bismillāhi awwalahū wa ākhirah',
      arti: 'Dengan nama Allah, di awal dan di akhirnya.',
      sumber: 'HR. Abu Dawud & Tirmidzi',
      kategori: DoaHarianKategori.makan,
      icon: Icons.restaurant_menu,
      tone: 1,
    ),
    DoaHarian(
      id: 'sesudah_makan',
      judul: 'Doa Sesudah Makan',
      arab:
          'اَلْحَمْدُ لِلّٰهِ الَّذِيْ أَطْعَمَنِيْ هٰذَا وَرَزَقَنِيْهِ مِنْ غَيْرِ حَوْلٍ مِنِّيْ وَلَا قُوَّةٍ',
      latin:
          'Alḥamdulillāhilladzī aṭ‘amanī hādzā wa razaqanīhi min ghairi ḥaulin minnī wa lā quwwah',
      arti:
          'Segala puji bagi Allah yang telah memberiku makanan ini dan merezekikannya kepadaku tanpa daya dan kekuatan dariku.',
      sumber: 'HR. Abu Dawud & Tirmidzi',
      kategori: DoaHarianKategori.makan,
      icon: Icons.local_dining_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'sebelum_tidur',
      judul: 'Doa Sebelum Tidur',
      arab: 'بِاسْمِكَ اللّٰهُمَّ أَمُوْتُ وَأَحْيَا',
      latin: 'Bismikallāhumma amūtu wa aḥyā',
      arti: 'Dengan nama-Mu ya Allah, aku mati dan aku hidup.',
      sumber: 'HR. Bukhari',
      kategori: DoaHarianKategori.pagiPetang,
      icon: Icons.bedtime_outlined,
      tone: 2,
    ),
    DoaHarian(
      id: 'pagi_hari',
      judul: 'Doa Pagi Hari',
      arab:
          'اَللّٰهُمَّ بِكَ أَصْبَحْنَا وَبِكَ أَمْسَيْنَا وَبِكَ نَحْيَا وَبِكَ نَمُوْتُ وَإِلَيْكَ النُّشُوْرُ',
      latin:
          'Allāhumma bika aṣbaḥnā wa bika amsainā wa bika naḥyā wa bika namūtu wa ilaikan-nusyūr',
      arti:
          'Ya Allah, dengan-Mu kami memasuki pagi dan petang, dengan-Mu kami hidup dan mati, dan kepada-Mu kami dibangkitkan.',
      sumber: 'HR. Tirmidzi',
      kategori: DoaHarianKategori.pagiPetang,
      icon: Icons.wb_sunny_outlined,
      tone: 1,
    ),
    DoaHarian(
      id: 'petang_hari',
      judul: 'Doa Petang Hari',
      arab:
          'اَللّٰهُمَّ بِكَ أَمْسَيْنَا وَبِكَ أَصْبَحْنَا وَبِكَ نَحْيَا وَبِكَ نَمُوْتُ وَإِلَيْكَ الْمَصِيْرُ',
      latin:
          'Allāhumma bika amsainā wa bika aṣbaḥnā wa bika naḥyā wa bika namūtu wa ilaikal-maṣīr',
      arti:
          'Ya Allah, dengan-Mu kami memasuki petang dan pagi, dengan-Mu kami hidup dan mati, dan kepada-Mu tempat kembali.',
      sumber: 'HR. Tirmidzi',
      kategori: DoaHarianKategori.pagiPetang,
      icon: Icons.wb_twilight,
      tone: 2,
    ),
    DoaHarian(
      id: 'masuk_rumah',
      judul: 'Doa Masuk Rumah',
      arab:
          'بِسْمِ اللّٰهِ وَلَجْنَا وَبِسْمِ اللّٰهِ خَرَجْنَا وَعَلَى اللّٰهِ رَبِّنَا تَوَكَّلْنَا',
      latin:
          'Bismillāhi walajnā wa bismillāhi kharajnā wa ‘alallāhi rabbinā tawakkalnā',
      arti:
          'Dengan nama Allah kami masuk, dengan nama Allah kami keluar, dan kepada Allah Tuhan kami, kami bertawakal.',
      sumber: 'HR. Abu Dawud',
      kategori: DoaHarianKategori.rumah,
      icon: Icons.home_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'masuk_kamar_mandi',
      judul: 'Doa Masuk Kamar Mandi',
      arab: 'اَللّٰهُمَّ إِنِّيْ أَعُوْذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ',
      latin: 'Allāhumma innī a‘ūdzu bika minal-khubutsi wal-khabā’its',
      arti:
          'Ya Allah, aku berlindung kepada-Mu dari setan laki-laki dan setan perempuan.',
      sumber: 'HR. Bukhari & Muslim',
      kategori: DoaHarianKategori.rumah,
      icon: Icons.water_drop_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'keluar_kamar_mandi',
      judul: 'Doa Keluar Kamar Mandi',
      arab: 'غُفْرَانَكَ',
      latin: 'Ghufrānak',
      arti: 'Aku memohon ampunan-Mu.',
      sumber: 'HR. Abu Dawud & Tirmidzi',
      kategori: DoaHarianKategori.rumah,
      icon: Icons.meeting_room_outlined,
      tone: 1,
    ),
    DoaHarian(
      id: 'keluar_masjid',
      judul: 'Doa Keluar Masjid',
      arab: 'اَللّٰهُمَّ إِنِّيْ أَسْأَلُكَ مِنْ فَضْلِكَ',
      latin: 'Allāhumma innī as’aluka min faḍlik',
      arti: 'Ya Allah, sesungguhnya aku memohon karunia-Mu.',
      sumber: 'HR. Muslim',
      kategori: DoaHarianKategori.masjid,
      icon: Icons.logout,
      tone: 2,
    ),
    DoaHarian(
      id: 'setelah_wudhu',
      judul: 'Doa Setelah Wudhu',
      arab:
          'أَشْهَدُ أَنْ لَا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيْكَ لَهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُوْلُهُ',
      latin:
          'Asyhadu an lā ilāha illallāhu waḥdahū lā syarīka lah, wa asyhadu anna Muḥammadan ‘abduhū wa rasūluh',
      arti:
          'Aku bersaksi tiada tuhan selain Allah semata, tiada sekutu bagi-Nya, dan aku bersaksi bahwa Muhammad adalah hamba dan utusan-Nya.',
      sumber: 'HR. Muslim',
      kategori: DoaHarianKategori.masjid,
      icon: Icons.water_drop_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'berpakaian',
      judul: 'Doa Memakai Pakaian',
      arab:
          'اَلْحَمْدُ لِلّٰهِ الَّذِيْ كَسَانِيْ هٰذَا وَرَزَقَنِيْهِ مِنْ غَيْرِ حَوْلٍ مِنِّيْ وَلَا قُوَّةٍ',
      latin:
          'Alḥamdulillāhilladzī kasānī hādzā wa razaqanīhi min ghairi ḥaulin minnī wa lā quwwah',
      arti:
          'Segala puji bagi Allah yang telah memakaikan pakaian ini kepadaku dan merezekikannya tanpa daya dan kekuatan dariku.',
      sumber: 'HR. Abu Dawud & Tirmidzi',
      kategori: DoaHarianKategori.rumah,
      icon: Icons.checkroom,
      tone: 1,
    ),
    DoaHarian(
      id: 'turun_hujan',
      judul: 'Doa Ketika Turun Hujan',
      arab: 'اَللّٰهُمَّ صَيِّبًا نَافِعًا',
      latin: 'Allāhumma ṣayyiban nāfi‘ā',
      arti: 'Ya Allah, jadikanlah hujan ini hujan yang bermanfaat.',
      sumber: 'HR. Bukhari',
      kategori: DoaHarianKategori.perjalanan,
      icon: Icons.umbrella_outlined,
      tone: 0,
    ),
    DoaHarian(
      id: 'sapu_jagat',
      judul: 'Doa Kebaikan Dunia Akhirat',
      arab:
          'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      latin:
          'Rabbanā ātinā fid-dunyā ḥasanah, wa fil-ākhirati ḥasanah, wa qinā ‘adzāban-nār',
      arti:
          'Ya Tuhan kami, berilah kami kebaikan di dunia dan kebaikan di akhirat, dan lindungilah kami dari azab neraka.',
      sumber: 'QS. Al-Baqarah: 201',
      kategori: DoaHarianKategori.keluarga,
      icon: Icons.auto_awesome_outlined,
      tone: 1,
    ),
    DoaHarian(
      id: 'keluarga',
      judul: 'Doa untuk Keluarga',
      arab:
          'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِيْنَ إِمَامًا',
      latin:
          'Rabbanā hab lanā min azwājinā wa dzurriyyātinā qurrata a‘yun, waj‘alnā lil-muttaqīna imāmā',
      arti:
          'Ya Tuhan kami, anugerahkanlah kepada kami pasangan dan keturunan sebagai penyejuk hati, dan jadikanlah kami pemimpin bagi orang-orang yang bertakwa.',
      sumber: 'QS. Al-Furqan: 74',
      kategori: DoaHarianKategori.keluarga,
      icon: Icons.family_restroom,
      tone: 2,
    ),
    DoaHarian(
      id: 'tambah_ilmu',
      judul: 'Doa Mohon Tambahan Ilmu',
      arab: 'رَبِّ زِدْنِيْ عِلْمًا',
      latin: 'Rabbi zidnī ‘ilmā',
      arti: 'Ya Tuhanku, tambahkanlah ilmu kepadaku.',
      sumber: 'QS. Thaha: 114',
      kategori: DoaHarianKategori.pagiPetang,
      icon: Icons.school_outlined,
      tone: 0,
    ),
  ];

  /// Doa pilihan berganti setiap hari.
  static DoaHarian featured(DateTime day) {
    final ordinal = DateTime.utc(day.year, day.month, day.day)
        .difference(DateTime.utc(2024))
        .inDays;
    final list = all;
    return list[ordinal % list.length];
  }
}

/// Progres hafalan per doa: 0 belum, 1..2 sedang dihafal, 3 hafal.
class DoaHafalanStore {
  DoaHafalanStore._();

  static const int steps = 3;
  static const _key = 'hh_doa_hafalan';

  static Map<String, int> load() {
    final raw = PreferencesService.getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  static void save(Map<String, int> map) =>
      PreferencesService.setString(_key, jsonEncode(map));

  static int hafalCount(Map<String, int> map) =>
      map.values.where((v) => v >= steps).length;
}
