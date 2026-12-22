-- Terjemahan hadits untuk bahasa apa pun (en, zh, ja, ...), satu baris per hadits per bahasa.
-- Indonesia tetap di hadits_konten.Isi_Indonesia (bahasa dasar / fallback).
-- Bahasa baru = INSERT baris dengan kode lang baru (ISO 639-1, mis. 'zh', 'ja'), tanpa perubahan skema atau kode.
CREATE TABLE IF NOT EXISTS hadits_terjemahan (
    namaTabel TEXT NOT NULL,
    NoHdt INTEGER NOT NULL,
    lang TEXT NOT NULL,
    isi TEXT NOT NULL,
    PRIMARY KEY (namaTabel, NoHdt, lang)
);
INSERT OR REPLACE INTO hadits_terjemahan (namaTabel, NoHdt, lang, isi)
  SELECT namaTabel, NoHdt, 'en', Isi_Inggris FROM hadits_en;
DROP TABLE hadits_en;
