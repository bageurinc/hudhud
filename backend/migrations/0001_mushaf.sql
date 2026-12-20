CREATE TABLE IF NOT EXISTS mushaf_pages (
  mode TEXT NOT NULL CHECK (mode IN ('indonesia', 'madinah', 'tajwid')),
  sequence INTEGER NOT NULL CHECK (sequence BETWEEN 1 AND 620),
  page_number INTEGER NOT NULL CHECK (page_number BETWEEN 1 AND 604),
  surah_name TEXT NOT NULL,
  image_url TEXT NOT NULL,
  PRIMARY KEY (mode, sequence)
);
CREATE INDEX IF NOT EXISTS idx_mushaf_pages_page ON mushaf_pages(mode, page_number);

CREATE TABLE IF NOT EXISTS mushaf_ayah_coordinates (
  mode TEXT NOT NULL DEFAULT 'tajwid' CHECK (mode IN ('indonesia', 'madinah', 'tajwid')),
  page_sequence INTEGER NOT NULL,
  surah_number INTEGER NOT NULL CHECK (surah_number BETWEEN 1 AND 114),
  ayah_number INTEGER NOT NULL CHECK (ayah_number > 0),
  surah_name TEXT NOT NULL DEFAULT '',
  arabic_text TEXT NOT NULL DEFAULT '',
  bounding_box TEXT NOT NULL,
  marker_box TEXT NOT NULL,
  highlight_boxes TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published')),
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (mode, page_sequence, surah_number, ayah_number, status),
  FOREIGN KEY (mode, page_sequence) REFERENCES mushaf_pages(mode, sequence) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_mushaf_ayah_page_status
  ON mushaf_ayah_coordinates(mode, page_sequence, status);
