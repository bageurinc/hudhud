-- Gambar mushaf Indonesia dan Tajwid pindah dari nos.wjv-1.neo.id ke R2 (masjid-media, mushaf/<mode>/NNN.webp).
-- Path relatif; Worker menambahkan origin-nya (pagesWithOrigin).
UPDATE mushaf_pages SET image_url = '/media/mushaf/indonesia/' || substr(image_url, -8)
  WHERE mode = 'indonesia' AND image_url LIKE 'https://nos.wjv-1.neo.id/%';
UPDATE mushaf_pages SET image_url = '/media/mushaf/tajwid/' || substr(image_url, -8)
  WHERE mode = 'tajwid' AND image_url LIKE 'https://nos.wjv-1.neo.id/%';
-- Ikon sosmed ke R2 (assets/); foto profil lama di host lama sudah hilang (404), jadi dikosongkan.
UPDATE sosmed SET icon = 'https://hud2.bageur-inc.workers.dev/media/assets/' || replace(icon, 'https://nos.wjv-1.neo.id/marbot/assets/', '')
  WHERE icon LIKE 'https://nos.wjv-1.neo.id/marbot/assets/%';
UPDATE users SET photo = NULL WHERE photo LIKE 'https://nos.wjv-1.neo.id/%';
