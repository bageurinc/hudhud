-- Konten doa per bahasa yang berdiri sendiri (tanpa pasangan di tabel Indonesia `doa`).
-- Contoh: Hisnul Muslim Inggris punya 132 bab / 268 doa sendiri; tiap bahasa boleh punya sebagian saja.
-- Bahasa yang punya baris di doa_bahasa_kategori dilayani dari dua tabel ini oleh /doa/category, /doa/list, /doa/detail
-- dan /doa?lang=; bahasa tanpa baris tetap memakai tabel Indonesia + konten_terjemahan (fallback).
-- ID unik lintas bahasa agar bookmark/detail tidak bentrok: doa Indonesia < 100000, kategori Indonesia < 1000,
-- Inggris: kategori 1000+, doa 100000+. Bahasa berikutnya memakai rentang sendiri (mis. 2000+/200000+).
-- ref = kunci stabil dari sumber (mis. 'hisn:12'), dipakai impor ulang tanpa menggeser ID.
CREATE TABLE IF NOT EXISTS doa_bahasa_kategori (
    id INTEGER PRIMARY KEY,
    lang TEXT NOT NULL,
    urutan INTEGER NOT NULL DEFAULT 0,
    nama TEXT NOT NULL,
    icon TEXT
);
CREATE INDEX IF NOT EXISTS idx_doa_bahasa_kategori_lang ON doa_bahasa_kategori(lang, urutan);
CREATE TABLE IF NOT EXISTS doa_bahasa (
    id INTEGER PRIMARY KEY,
    lang TEXT NOT NULL,
    kategori_id INTEGER NOT NULL,
    ref TEXT NOT NULL,
    urutan INTEGER NOT NULL DEFAULT 0,
    judul TEXT NOT NULL DEFAULT '',
    teks_arab TEXT NOT NULL DEFAULT '',
    teks_latin TEXT,
    terjemahan TEXT NOT NULL DEFAULT '',
    riwayat TEXT,
    UNIQUE(lang, ref)
);
CREATE INDEX IF NOT EXISTS idx_doa_bahasa_kat ON doa_bahasa(lang, kategori_id, urutan);
