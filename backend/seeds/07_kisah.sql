INSERT OR IGNORE INTO kisah_kategori (id, slug, nama, urutan) VALUES
  (1, 'para-nabi', 'Kisah Para Nabi', 1),
  (2, 'sejarah-islam', 'Sejarah Islam', 2),
  (3, 'sahabat-nabi', 'Sahabat Nabi', 3),
  (4, 'para-imam', 'Para Imam', 4),
  (5, 'cerita-populer', 'Cerita Populer Islami', 5);

INSERT OR IGNORE INTO kisah (kategori_id, slug, status, published_at, reviewed_at) VALUES
  (1, 'nabi-yusuf-dan-kesabaran', 'published', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
  (2, 'perjalanan-hijrah-ke-madinah', 'published', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
  (3, 'abu-bakar-di-gua-tsaur', 'published', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
  (4, 'imam-syafii-dan-ilmu', 'published', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
  (5, 'ashabul-kahfi', 'published', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT OR IGNORE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
SELECT id, 'id', 'Nabi Yusuf dan Kesabaran',
  'Dari ujian keluarga hingga pertemuan kembali, kisah Nabi Yusuf mengajak kita melihat kesabaran dan harapan.',
  'Nabi Yusuf mengalami perpisahan dengan keluarganya dan berbagai ujian. Surah Yusuf menuturkan perjalanan itu secara berurutan, termasuk masa ketika beliau dipenjara dan saat akhirnya bertemu kembali dengan keluarganya.\n\nBacalah kisah lengkapnya pada sumber di bawah. Ringkasan ini hanya pengantar dan tidak menggantikan ayat Al-Quran.',
  'Al-Quran, Surah Yusuf (12):1–111\nhttps://quran.com/12'
FROM kisah WHERE slug = 'nabi-yusuf-dan-kesabaran';

INSERT OR IGNORE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
SELECT id, 'id', 'Perjalanan Hijrah ke Madinah',
  'Hijrah menjadi bagian penting perjalanan Nabi Muhammad dan para sahabat menuju Madinah.',
  'Ketika kaum Muslim menghadapi tekanan di Makkah, sebagian dari mereka berhijrah ke Madinah. Riwayat Aisyah dalam Sahih al-Bukhari menceritakan persiapan perjalanan Nabi Muhammad bersama Abu Bakar, termasuk masa singgah di gua.\n\nPeristiwa ini mengingatkan tentang ikhtiar, persiapan, dan kepercayaan kepada Allah. Bacalah riwayat lengkap untuk melihat konteks perjalanannya.',
  'Sahih al-Bukhari 3905\nhttps://sunnah.com/bukhari:3905'
FROM kisah WHERE slug = 'perjalanan-hijrah-ke-madinah';

INSERT OR IGNORE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
SELECT id, 'id', 'Abu Bakar di Gua Tsaur',
  'Sebuah potongan perjalanan hijrah tentang persahabatan dan ketenangan di tengah kesulitan.',
  'Al-Quran menyebut saat Nabi Muhammad berada di gua bersama seorang sahabat dan menenangkannya dengan mengingat pertolongan Allah. Riwayat Sahih al-Bukhari menjelaskan bahwa sahabat yang mendampingi beliau adalah Abu Bakar.\n\nKisah singkat ini mengajak kita membaca kembali sumber aslinya dan merenungkan arti pendampingan dalam masa sulit.',
  'Al-Quran, At-Taubah (9):40\nhttps://quran.com/9/40\nSahih al-Bukhari 4663\nhttps://sunnah.com/bukhari:4663'
FROM kisah WHERE slug = 'abu-bakar-di-gua-tsaur';

INSERT OR IGNORE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
SELECT id, 'id', 'Imam Syafii dan Warisan Ilmu',
  'Mengenal singkat seorang ulama yang pemikirannya terus dipelajari hingga kini.',
  'Muhammad bin Idris al-Syafii dikenal sebagai tokoh penting dalam perkembangan fikih Islam. Mazhab Syafii mengambil nama darinya. Karya dan pemikirannya menjadi bagian dari tradisi pembelajaran hukum Islam lintas generasi.\n\nPengantar ini berfokus pada peran keilmuannya. Riwayat rinci kehidupan beliau perlu dibaca dari kajian sejarah yang menyebutkan sumbernya.',
  'TDV Islam Ansiklopedisi, Safii\nhttps://islamansiklopedisi.org.tr/safii'
FROM kisah WHERE slug = 'imam-syafii-dan-ilmu';

INSERT OR IGNORE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
SELECT id, 'id', 'Ashabul Kahfi',
  'Kisah para pemuda penghuni gua yang disebut dalam Surah Al-Kahfi.',
  'Surah Al-Kahfi menceritakan sekelompok pemuda yang berlindung di sebuah gua dan memohon rahmat serta petunjuk kepada Allah. Al-Quran kemudian menerangkan bagaimana mereka dibangunkan kembali.\n\nAl-Quran juga mengingatkan agar tidak memperdebatkan rincian yang tidak dijelaskan dengan pasti. Karena itu, bacaan ini mengikuti inti kisah yang disebut dalam ayat.',
  'Al-Quran, Al-Kahfi (18):9–26\nhttps://quran.com/18/9-26'
FROM kisah WHERE slug = 'ashabul-kahfi';
