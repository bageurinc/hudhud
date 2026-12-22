-- Terjemahan konten server (doa, dzikir, artikel, kategori) untuk bahasa apa pun, per kolom.
-- Indonesia tetap di tabel aslinya (bahasa dasar / fallback). Bahasa baru = INSERT baris dengan kode lang baru.
-- tabel = nama tabel sumber ('doa', 'dzikir', 'doa_kategori', 'artikel', 'artikel_kategori'),
-- ref_id = id barisnya, field = nama kolom ('judul', 'terjemahan', 'konten', 'nama').
-- Kisah sudah punya kisah_terjemahan(locale) sendiri.
CREATE TABLE IF NOT EXISTS konten_terjemahan (
    tabel TEXT NOT NULL,
    ref_id INTEGER NOT NULL,
    field TEXT NOT NULL,
    lang TEXT NOT NULL,
    isi TEXT NOT NULL,
    PRIMARY KEY (tabel, ref_id, field, lang)
);
