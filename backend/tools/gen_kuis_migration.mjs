// Membangkitkan migrations/0019_kuis.sql dari bank soal di bawah. Jalankan: node tools/gen_kuis_migration.mjs
// Tambah soal baru = tambah baris migrasi baru (jangan ubah 0019 yang sudah terpasang).
import { writeFileSync } from 'node:fs';

// [kategori, tanya, [opsi], indeksBenar, penjelasan, tanyaEn, [opsiEn], penjelasanEn]
const Q = [
  ['rukun', 'Berapa jumlah rukun Islam?', ['3', '5', '6', '7'], 1, 'Rukun Islam ada lima: syahadat, sholat, zakat, puasa Ramadhan, dan haji bagi yang mampu.',
    'How many pillars of Islam are there?', ['3', '5', '6', '7'], 'There are five: shahada, prayer, zakat, fasting in Ramadan, and hajj for those who are able.'],
  ['rukun', 'Rukun Islam yang pertama adalah...', ['Sholat', 'Puasa', 'Syahadat', 'Zakat'], 2, 'Rukun Islam pertama adalah mengucapkan dua kalimat syahadat.',
    'The first pillar of Islam is...', ['Prayer', 'Fasting', 'Shahada', 'Zakat'], 'The first pillar is the declaration of faith, the shahada.'],
  ['rukun', 'Berapa jumlah rukun iman?', ['4', '5', '6', '7'], 2, 'Rukun iman ada enam: iman kepada Allah, malaikat, kitab, rasul, hari akhir, dan qadha qadar.',
    'How many articles of faith (arkan al-iman) are there?', ['4', '5', '6', '7'], 'Six: belief in Allah, the angels, the books, the messengers, the Last Day, and divine decree.'],
  ['rukun', 'Pada bulan apa umat Islam berpuasa wajib?', ['Rajab', 'Sya\'ban', 'Ramadhan', 'Syawal'], 2, 'Puasa wajib dilaksanakan sebulan penuh pada bulan Ramadhan.',
    'In which month do Muslims observe the obligatory fast?', ['Rajab', 'Sha\'ban', 'Ramadan', 'Shawwal'], 'The obligatory fast is observed for the whole month of Ramadan.'],
  ['sholat', 'Berapa kali sholat wajib dalam sehari semalam?', ['3', '4', '5', '6'], 2, 'Sholat wajib lima waktu: Subuh, Dzuhur, Ashar, Maghrib, dan Isya.',
    'How many obligatory prayers are there each day?', ['3', '4', '5', '6'], 'Five: Fajr, Dhuhr, Asr, Maghrib, and Isha.'],
  ['sholat', 'Sholat Subuh berjumlah berapa rakaat?', ['2', '3', '4', '5'], 0, 'Sholat Subuh dua rakaat.',
    'How many rak\'ahs is the Fajr prayer?', ['2', '3', '4', '5'], 'Fajr is two rak\'ahs.'],
  ['sholat', 'Sholat Maghrib berjumlah berapa rakaat?', ['2', '3', '4', '5'], 1, 'Sholat Maghrib tiga rakaat.',
    'How many rak\'ahs is the Maghrib prayer?', ['2', '3', '4', '5'], 'Maghrib is three rak\'ahs.'],
  ['sholat', 'Arah menghadap saat sholat disebut...', ['Mihrab', 'Kiblat', 'Saf', 'Imam'], 1, 'Kiblat adalah arah Ka\'bah di Makkah yang dihadap saat sholat.',
    'The direction Muslims face when praying is called...', ['Mihrab', 'Qibla', 'Saff', 'Imam'], 'The qibla is the direction of the Kaaba in Makkah.'],
  ['sholat', 'Sholat berjamaah pada hari Jumat bagi laki-laki disebut...', ['Sholat Id', 'Sholat Jumat', 'Sholat Tarawih', 'Sholat Dhuha'], 1, 'Sholat Jumat menggantikan sholat Dzuhur pada hari Jumat.',
    'The congregational prayer held by men on Friday is called...', ['Eid prayer', 'Jumu\'ah prayer', 'Taraweeh', 'Duha prayer'], 'The Friday (Jumu\'ah) prayer takes the place of Dhuhr on Fridays.'],
  ['quran', 'Berapa jumlah surah dalam Al-Qur\'an?', ['99', '110', '114', '120'], 2, 'Al-Qur\'an terdiri dari 114 surah.',
    'How many surahs are in the Qur\'an?', ['99', '110', '114', '120'], 'The Qur\'an has 114 surahs.'],
  ['quran', 'Surah pertama dalam Al-Qur\'an adalah...', ['Al-Baqarah', 'Al-Fatihah', 'An-Nas', 'Al-Ikhlas'], 1, 'Al-Fatihah adalah surah pembuka, dibaca di setiap rakaat sholat.',
    'The first surah of the Qur\'an is...', ['Al-Baqarah', 'Al-Fatihah', 'An-Nas', 'Al-Ikhlas'], 'Al-Fatihah is the opening surah, recited in every rak\'ah of prayer.'],
  ['quran', 'Surah terpanjang dalam Al-Qur\'an adalah...', ['Ali Imran', 'An-Nisa', 'Al-Baqarah', 'Al-Maidah'], 2, 'Al-Baqarah memiliki 286 ayat.',
    'The longest surah in the Qur\'an is...', ['Ali Imran', 'An-Nisa', 'Al-Baqarah', 'Al-Maidah'], 'Al-Baqarah has 286 verses.'],
  ['quran', 'Surah terakhir dalam mushaf adalah...', ['Al-Falaq', 'An-Nas', 'Al-Ikhlas', 'Al-Kautsar'], 1, 'An-Nas adalah surah ke-114, surah terakhir.',
    'The last surah in the mushaf is...', ['Al-Falaq', 'An-Nas', 'Al-Ikhlas', 'Al-Kawthar'], 'An-Nas is surah 114, the last one.'],
  ['quran', 'Surah terpendek dalam Al-Qur\'an, hanya tiga ayat, adalah...', ['Al-Ikhlas', 'Al-Kautsar', 'Al-Asr', 'An-Nasr'], 1, 'Al-Kautsar hanya memiliki tiga ayat pendek.',
    'The shortest surah, with only three verses, is...', ['Al-Ikhlas', 'Al-Kawthar', 'Al-Asr', 'An-Nasr'], 'Al-Kawthar has only three short verses.'],
  ['quran', 'Ayat Kursi terdapat dalam surah...', ['Al-Baqarah', 'Ali Imran', 'Yasin', 'Al-Mulk'], 0, 'Ayat Kursi adalah ayat ke-255 surah Al-Baqarah.',
    'Ayat al-Kursi is found in which surah?', ['Al-Baqarah', 'Ali Imran', 'Ya-Sin', 'Al-Mulk'], 'Ayat al-Kursi is verse 255 of Al-Baqarah.'],
  ['quran', 'Wahyu pertama yang diterima Nabi Muhammad SAW adalah surah...', ['Al-Alaq', 'Al-Fatihah', 'Al-Muddatsir', 'Al-Ikhlas'], 0, 'Lima ayat pertama surah Al-Alaq ("Iqra\'") turun lebih dahulu di Gua Hira.',
    'The first revelation received by Prophet Muhammad ﷺ was from surah...', ['Al-Alaq', 'Al-Fatihah', 'Al-Muddaththir', 'Al-Ikhlas'], 'The first five verses of Al-Alaq ("Iqra\'") were revealed first, in the Cave of Hira.'],
  ['quran', 'Malaikat yang menyampaikan wahyu kepada para nabi adalah...', ['Mikail', 'Israfil', 'Jibril', 'Izrail'], 2, 'Malaikat Jibril bertugas menyampaikan wahyu.',
    'Which angel conveyed revelation to the prophets?', ['Mikail', 'Israfil', 'Jibril', 'Izrail'], 'The angel Jibril (Gabriel) delivers revelation.'],
  ['nabi', 'Nabi Muhammad SAW lahir di kota...', ['Madinah', 'Makkah', 'Thaif', 'Yerusalem'], 1, 'Beliau lahir di Makkah pada tahun Gajah.',
    'Prophet Muhammad ﷺ was born in...', ['Madinah', 'Makkah', 'Taif', 'Jerusalem'], 'He was born in Makkah in the Year of the Elephant.'],
  ['nabi', 'Hijrah Nabi Muhammad SAW dari Makkah menuju kota...', ['Thaif', 'Madinah', 'Habasyah', 'Damaskus'], 1, 'Hijrah ke Madinah menjadi awal penanggalan Hijriyah.',
    'The Prophet ﷺ migrated from Makkah to...', ['Taif', 'Madinah', 'Abyssinia', 'Damascus'], 'The hijrah to Madinah marks the start of the Hijri calendar.'],
  ['nabi', 'Siapakah ibu Nabi Isa AS?', ['Asiyah', 'Maryam', 'Khadijah', 'Hajar'], 1, 'Maryam binti Imran, yang namanya menjadi satu surah dalam Al-Qur\'an.',
    'Who was the mother of Prophet Isa (Jesus)?', ['Asiyah', 'Maryam', 'Khadijah', 'Hajar'], 'Maryam (Mary) daughter of Imran, who has a surah named after her.'],
  ['nabi', 'Nabi yang dikenal membangun Ka\'bah bersama putranya, Ismail, adalah...', ['Nuh AS', 'Musa AS', 'Ibrahim AS', 'Yusuf AS'], 2, 'Ibrahim AS dan Ismail AS meninggikan fondasi Ka\'bah.',
    'Which prophet raised the foundations of the Kaaba with his son Ismail?', ['Nuh (Noah)', 'Musa (Moses)', 'Ibrahim (Abraham)', 'Yusuf (Joseph)'], 'Ibrahim and Ismail raised the foundations of the Kaaba.'],
  ['nabi', 'Nabi yang dimakan ikan besar dan berdoa di dalam perutnya adalah...', ['Yunus AS', 'Ayyub AS', 'Zakaria AS', 'Idris AS'], 0, 'Doa Nabi Yunus AS: "La ilaha illa anta subhanaka inni kuntu minazh-zhalimin."',
    'Which prophet was swallowed by a great fish and prayed from within it?', ['Yunus (Jonah)', 'Ayyub (Job)', 'Zakariyya', 'Idris'], 'The supplication of Yunus: "La ilaha illa anta subhanaka inni kuntu minaz-zalimin."'],
  ['sejarah', 'Perang pertama yang besar dalam Islam adalah perang...', ['Uhud', 'Badar', 'Khandaq', 'Hunain'], 1, 'Perang Badar terjadi pada 17 Ramadhan tahun 2 Hijriyah.',
    'The first major battle in Islam was the Battle of...', ['Uhud', 'Badr', 'Khandaq', 'Hunayn'], 'The Battle of Badr took place on 17 Ramadan, 2 AH.'],
  ['sejarah', 'Khalifah pertama setelah wafatnya Rasulullah SAW adalah...', ['Umar bin Khattab', 'Abu Bakar Ash-Shiddiq', 'Utsman bin Affan', 'Ali bin Abi Thalib'], 1, 'Abu Bakar Ash-Shiddiq RA menjadi khalifah pertama.',
    'The first caliph after the Prophet ﷺ passed away was...', ['Umar ibn al-Khattab', 'Abu Bakr as-Siddiq', 'Uthman ibn Affan', 'Ali ibn Abi Talib'], 'Abu Bakr as-Siddiq (RA) became the first caliph.'],
  ['sejarah', 'Istri pertama Nabi Muhammad SAW adalah...', ['Aisyah', 'Hafshah', 'Khadijah', 'Zainab'], 2, 'Khadijah binti Khuwailid RA, yang pertama beriman kepada beliau.',
    'The first wife of Prophet Muhammad ﷺ was...', ['Aisha', 'Hafsa', 'Khadija', 'Zaynab'], 'Khadija bint Khuwaylid (RA), the first to believe in him.'],
  ['sejarah', 'Peristiwa Isra Mi\'raj adalah perjalanan Nabi dari Masjidil Haram ke...', ['Masjid Nabawi', 'Masjidil Aqsa', 'Masjid Quba', 'Masjid Kufah'], 1, 'Dari Masjidil Haram ke Masjidil Aqsa, lalu naik ke langit (Mi\'raj).',
    'The Isra and Mi\'raj journey went from Masjid al-Haram to...', ['Masjid an-Nabawi', 'Masjid al-Aqsa', 'Masjid Quba', 'Masjid al-Kufa'], 'From Masjid al-Haram to Masjid al-Aqsa, then up through the heavens (Mi\'raj).'],
  ['akhlak', 'Ucapan yang disunnahkan ketika bertemu sesama Muslim adalah...', ['Selamat pagi', 'Assalamu\'alaikum', 'Halo', 'Permisi'], 1, 'Salam "Assalamu\'alaikum" (semoga keselamatan atasmu) disunnahkan dan dijawab "Wa\'alaikumussalam".',
    'The sunnah greeting when meeting a fellow Muslim is...', ['Good morning', 'Assalamu alaikum', 'Hello', 'Excuse me'], 'The greeting "Assalamu alaikum" (peace be upon you) is sunnah, answered with "Wa alaikumussalam".'],
  ['akhlak', 'Bacaan yang disunnahkan sebelum makan adalah...', ['Bismillah', 'Alhamdulillah', 'Subhanallah', 'Allahu Akbar'], 0, 'Membaca "Bismillah" sebelum makan, dan "Alhamdulillah" sesudahnya.',
    'What is sunnah to say before eating?', ['Bismillah', 'Alhamdulillah', 'Subhanallah', 'Allahu Akbar'], 'Say "Bismillah" before eating and "Alhamdulillah" afterwards.'],
  ['akhlak', 'Tangan yang disunnahkan untuk makan dan minum adalah tangan...', ['Kanan', 'Kiri', 'Keduanya', 'Bebas'], 0, 'Rasulullah SAW menganjurkan makan dan minum dengan tangan kanan.',
    'Which hand is sunnah to use for eating and drinking?', ['Right', 'Left', 'Both', 'Either'], 'The Prophet ﷺ encouraged eating and drinking with the right hand.'],
  ['akhlak', 'Sedekah wajib tahunan atas harta yang mencapai nisab disebut...', ['Infaq', 'Zakat', 'Wakaf', 'Hibah'], 1, 'Zakat mal wajib bila harta mencapai nisab dan haul.',
    'The obligatory charity on wealth that reaches the nisab is called...', ['Infaq', 'Zakat', 'Waqf', 'Hibah'], 'Zakat on wealth is due once it reaches the nisab and a full lunar year passes.'],
  ['sholat', 'Bersuci sebelum sholat dengan membasuh anggota tertentu disebut...', ['Wudhu', 'Tayamum', 'Istinja', 'Ihram'], 0, 'Wudhu membasuh wajah, tangan, mengusap kepala, dan membasuh kaki.',
    'Washing certain body parts before prayer is called...', ['Wudu', 'Tayammum', 'Istinja', 'Ihram'], 'Wudu: washing the face and arms, wiping the head, and washing the feet.'],
  ['rukun', 'Ibadah haji dilaksanakan di kota...', ['Madinah', 'Makkah', 'Thaif', 'Jeddah'], 1, 'Haji dilaksanakan di Makkah dan sekitarnya (Arafah, Muzdalifah, Mina).',
    'The hajj pilgrimage is performed in...', ['Madinah', 'Makkah', 'Taif', 'Jeddah'], 'Hajj takes place in Makkah and around it (Arafah, Muzdalifah, Mina).'],
];

const q = (s) => `'${s.replace(/'/g, "''")}'`;
const lines = [
  '-- Kuis harian: bank soal pilihan ganda. Dasar = Indonesia di kuis_soal; Inggris di konten_terjemahan (tabel kuis_soal, field pertanyaan/opsi/penjelasan).',
  '-- opsi = JSON array teks pilihan; benar = indeks (0-based) pilihan yang benar. Dibangkitkan oleh tools/gen_kuis_migration.mjs.',
  'CREATE TABLE IF NOT EXISTS kuis_soal (',
  '    id INTEGER PRIMARY KEY,',
  '    kategori TEXT NOT NULL,',
  '    pertanyaan TEXT NOT NULL,',
  '    opsi TEXT NOT NULL,',
  '    benar INTEGER NOT NULL,',
  '    penjelasan TEXT NOT NULL DEFAULT \'\'',
  ');',
];
Q.forEach(([k, t, o, a, p, te, oe, pe], i) => {
  const id = i + 1;
  lines.push(`INSERT INTO kuis_soal (id, kategori, pertanyaan, opsi, benar, penjelasan) VALUES (${id}, ${q(k)}, ${q(t)}, ${q(JSON.stringify(o))}, ${a}, ${q(p)});`);
  lines.push(`INSERT INTO konten_terjemahan (tabel, ref_id, field, lang, isi) VALUES ('kuis_soal', ${id}, 'pertanyaan', 'en', ${q(te)}), ('kuis_soal', ${id}, 'opsi', 'en', ${q(JSON.stringify(oe))}), ('kuis_soal', ${id}, 'penjelasan', 'en', ${q(pe)});`);
});
writeFileSync(new URL('../migrations/0019_kuis.sql', import.meta.url), lines.join('\n') + '\n');
console.log(Q.length, 'soal');
