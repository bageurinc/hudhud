-- Terjemahan ayat untuk bahasa apa pun (en, zh, ja, ...), satu baris per ayat per bahasa.
-- Indonesia tetap di ayat.terjemahan (bahasa dasar / fallback). Bahasa baru = INSERT dengan kode lang baru.
CREATE TABLE IF NOT EXISTS ayat_terjemahan (
    surah_id INTEGER NOT NULL,
    nomor_ayat INTEGER NOT NULL,
    lang TEXT NOT NULL,
    terjemahan TEXT NOT NULL,
    PRIMARY KEY (surah_id, nomor_ayat, lang)
);
INSERT OR REPLACE INTO ayat_terjemahan (surah_id, nomor_ayat, lang, terjemahan)
  SELECT surah_id, nomor_ayat, 'en', terjemahan FROM ayat_en;
DROP TABLE ayat_en;
