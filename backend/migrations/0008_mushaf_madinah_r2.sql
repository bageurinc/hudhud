-- Mushaf Madinah: gambar halaman dirender dari font resmi KFGQPC dan disimpan di
-- R2 Hudhud (tools/mushaf_madinah, workflow mushaf-madinah-r2.yml). URL relatif
-- terhadap Worker; rute /mushaf menambahkan origin-nya.
UPDATE mushaf_pages
   SET image_url = '/media/mushaf/madinah/' || printf('%03d', page_number) || '.webp'
 WHERE mode = 'madinah';
