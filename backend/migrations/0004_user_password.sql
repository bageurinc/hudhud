-- Login email + kata sandi (Hudhud).
-- Tabel users dibuat oleh schema.sql; CREATE IF NOT EXISTS membuat migrasi ini
-- tetap jalan di DB kosong (validasi CI) tanpa mengubah tabel yang sudah ada.
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    google_id TEXT UNIQUE,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    photo TEXT,
    total_sedekah INTEGER DEFAULT 0,
    role TEXT DEFAULT 'jamaah',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Hash PBKDF2-SHA256, format "iterasi:salt:hash" (base64).
ALTER TABLE users ADD COLUMN password_hash TEXT;
