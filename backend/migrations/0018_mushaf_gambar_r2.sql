-- Gambar mushaf Indonesia dan Tajwid pindah dari nos.wjv-1.neo.id ke R2 (masjid-media, mushaf/<mode>/NNN.webp).
-- Path relatif; Worker menambahkan origin-nya (pagesWithOrigin).
UPDATE mushaf_pages SET image_url = '/media/mushaf/indonesia/' || substr(image_url, -8)
  WHERE mode = 'indonesia' AND image_url LIKE 'https://nos.wjv-1.neo.id/%';
UPDATE mushaf_pages SET image_url = '/media/mushaf/tajwid/' || substr(image_url, -8)
  WHERE mode = 'tajwid' AND image_url LIKE 'https://nos.wjv-1.neo.id/%';
