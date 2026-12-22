-- Penanda versi cache edge. CMS menaikkan `cache_epoch` setiap kali data diubah; kunci cache edge memuat nilainya,
-- jadi hasil edit langsung tampil di app tanpa menunggu cache 24 jam habis.
CREATE TABLE IF NOT EXISTS cms_meta (
    k TEXT PRIMARY KEY,
    v INTEGER NOT NULL DEFAULT 0
);
INSERT OR IGNORE INTO cms_meta (k, v) VALUES ('cache_epoch', 0);
