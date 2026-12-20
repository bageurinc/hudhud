# Mushaf Madinah (KFGQPC) untuk mode `madinah`

Gambar 604 halaman Mushaf Madinah (cetakan KFGQPC 1405 H, riwayat Hafs) dibuat
dari **font halaman resmi King Fahd Glorious Quran Printing Complex**
(`QCF_P001.TTF` … `QCF_P604.TTF`, `QCF_BSML.TTF`) dan data posisi glyph per baris
dari [quran/quran.com-images](https://github.com/quran/quran.com-images) (commit
`dbda5689691defc7e3b28314cc2d035ff027795c`), sumber yang sama dengan gambar
halaman Quran.com.

- Lisensi font KFGQPC: boleh dipakai, disalin, dan disebarkan gratis; tidak boleh
  dijual, diubah, atau dibongkar. Font tidak diubah: tiap glyph digambar apa
  adanya, skrip hanya mengatur letak baris dan ukuran.
- Hasil: WebP 1260 px, latar transparan, di R2 `masjid-media/mushaf/madinah/NNN.webp`,
  disajikan Worker di `/media/mushaf/madinah/NNN.webp`.

Dibuat dan diunggah oleh workflow manual `.github/workflows/mushaf-madinah-r2.yml`:

```bash
python3 build_db.py <quran.com-images>/sql/02-database.sql glyph.db
GLYPH_DB=glyph.db python3 render.py <quran.com-images>/res/fonts out 1260 1 604
```
