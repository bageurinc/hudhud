-- Notifikasi punya pemilik: user_id NULL = siaran untuk semua pengguna,
-- selain itu hanya untuk pengguna tersebut (dibaca lewat JWT).
-- Tabel dibuat oleh schema.sql; CREATE IF NOT EXISTS agar migrasi juga jalan di DB kosong.
CREATE TABLE IF NOT EXISTS notifikasi (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    judul TEXT NOT NULL,
    pesan TEXT NOT NULL,
    tipe TEXT DEFAULT 'info',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE notifikasi ADD COLUMN user_id INTEGER;
CREATE INDEX IF NOT EXISTS idx_notifikasi_user ON notifikasi(user_id, id);

-- Notifikasi transaksi donasi era Marbot milik pengguna tertentu yang tidak tercatat.
-- Diberi pemilik 0 (tidak ada pengguna dengan id 0) supaya tidak tampil ke siapa pun.
UPDATE notifikasi SET user_id = 0 WHERE judul = 'Transaksi Berhasil';
