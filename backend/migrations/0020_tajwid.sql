-- Tajwid berwarna yang bisa diverifikasi dan diubah realtime lewat CMS (tanpa update aplikasi).
-- tajwid_hukum: daftar hukum + warna + teks legenda (id/en). `urut` dipakai anotasi sebagai penunjuk hukum.
-- tajwid_ayat: anotasi per ayat, "mulai,akhir,urut;..." (indeks UTF-16 pada ayat.teks_arab). `panjang` = panjang teks
-- saat dianotasi: bila teks ayat berubah, app memakai mesin lokal sebagai cadangan. sumber: 'mesin' | 'manual'.
CREATE TABLE IF NOT EXISTS tajwid_hukum (
    kode TEXT PRIMARY KEY,
    urut INTEGER NOT NULL UNIQUE,
    warna_terang TEXT NOT NULL,
    warna_gelap TEXT NOT NULL,
    judul_id TEXT NOT NULL,
    judul_en TEXT NOT NULL,
    deskripsi_id TEXT NOT NULL,
    deskripsi_en TEXT NOT NULL,
    aktif INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS tajwid_ayat (
    surah_id INTEGER NOT NULL,
    nomor_ayat INTEGER NOT NULL,
    panjang INTEGER NOT NULL,
    anotasi TEXT NOT NULL DEFAULT '',
    sumber TEXT NOT NULL DEFAULT 'mesin',
    diverifikasi INTEGER NOT NULL DEFAULT 0,
    catatan TEXT,
    diubah TEXT,
    PRIMARY KEY (surah_id, nomor_ayat)
);
INSERT OR IGNORE INTO tajwid_hukum (kode, urut, warna_terang, warna_gelap, judul_id, judul_en, deskripsi_id, deskripsi_en, aktif) VALUES
('ghunnah', 1, '#1E8E3E', '#4ADE80', 'Ghunnah', 'Ghunnah', 'Nun atau mim bertasydid, dengung 2 harakat', 'Noon or meem with shaddah, nasal sound for 2 counts', 1),
('ikhfa', 2, '#D97706', '#FBBF24', 'Ikhfa haqiqi', 'Ikhfa haqiqi', 'Nun mati atau tanwin sebelum 15 huruf ikhfa, dibaca samar dengan dengung', 'Noon sakinah or tanween before the 15 ikhfa letters, a light nasal sound', 1),
('idgham_ghunnah', 3, '#0E7490', '#22D3EE', 'Idgham bighunnah', 'Idgham with ghunnah', 'Nun mati atau tanwin bertemu ي ن م و di kata berikutnya, melebur dengan dengung', 'Noon sakinah or tanween meeting ي ن م و in the next word, merged with a nasal sound', 1),
('idgham_bila', 4, '#64748B', '#94A3B8', 'Idgham bilaghunnah', 'Idgham without ghunnah', 'Nun mati atau tanwin bertemu ل atau ر, melebur tanpa dengung', 'Noon sakinah or tanween meeting ل or ر, merged without a nasal sound', 1),
('iqlab', 5, '#7C3AED', '#A78BFA', 'Iqlab', 'Iqlab', 'Nun mati atau tanwin sebelum ب, dibaca mim samar', 'Noon sakinah or tanween before ب, pronounced as a light meem', 1),
('syafawi', 6, '#DB2777', '#F472B6', 'Syafawi', 'Shafawi', 'Mim mati sebelum ب (ikhfa syafawi) atau م (idgham mimi)', 'Meem sakinah before ب (ikhfa shafawi) or م (idgham mimi)', 1),
('qalqalah', 7, '#2563EB', '#60A5FA', 'Qalqalah', 'Qalqalah', 'Huruf ق ط ب ج د mati atau saat berhenti, dipantulkan', 'The letters ق ط ب ج د when silent or when stopping, with an echo', 1),
('madd_asli', 8, '#E2542B', '#FB923C', 'Mad asli (thabi''i)', 'Natural madd (asli)', 'Bacaan panjang 2 harakat', 'Natural lengthening, 2 counts', 1),
('madd_wajib', 9, '#C81E1E', '#F87171', 'Mad wajib dan jaiz', 'Madd wajib and jaiz', 'Mad sebelum hamzah, 4 sampai 5 harakat', 'Madd before a hamzah, 4 to 5 counts', 1),
('madd_lazim', 10, '#8A0F0F', '#FCA5A5', 'Mad lazim', 'Madd lazim', 'Mad sebelum huruf bertasydid atau mati, 6 harakat', 'Madd before a shaddah or silent letter, 6 counts', 1),
('madd_arid', 11, '#B45309', '#FCD34D', 'Mad ''arid lissukun', 'Madd ''arid lissukun', 'Mad di akhir ayat saat berhenti, 2, 4 atau 6 harakat', 'Madd at the end of an ayah when stopping, 2, 4 or 6 counts', 1),
('lam_syamsiyah', 12, '#94A3B8', '#64748B', 'Lam syamsiyah', 'Lam shamsiyyah', 'Lam pada ال yang tidak dibaca karena melebur ke huruf sesudahnya', 'The lam of ال that is not pronounced because it merges into the next letter', 1);
