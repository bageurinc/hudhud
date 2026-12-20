-- Tafsir per ayat. Diisi otomatis oleh Worker saat surah pertama kali diminta
-- (GET /quran/tafsir/:surah/:ayah), dari data Tafsir Kemenag RI.
CREATE TABLE IF NOT EXISTS tafsir (
    surah INTEGER NOT NULL,
    ayah INTEGER NOT NULL,
    source TEXT NOT NULL DEFAULT 'kemenag',
    text TEXT NOT NULL,
    PRIMARY KEY (surah, ayah, source)
);
