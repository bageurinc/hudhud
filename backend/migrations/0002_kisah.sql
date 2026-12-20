CREATE TABLE IF NOT EXISTS kisah_kategori (
  id INTEGER PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  nama TEXT NOT NULL,
  urutan INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS kisah (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kategori_id INTEGER NOT NULL REFERENCES kisah_kategori(id),
  slug TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published')),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  published_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_kisah_status_kategori ON kisah(status, kategori_id, id DESC);

CREATE TABLE IF NOT EXISTS kisah_terjemahan (
  kisah_id INTEGER NOT NULL REFERENCES kisah(id) ON DELETE CASCADE,
  locale TEXT NOT NULL,
  judul TEXT NOT NULL,
  ringkasan TEXT NOT NULL,
  isi TEXT NOT NULL,
  rujukan TEXT NOT NULL,
  PRIMARY KEY (kisah_id, locale)
);
