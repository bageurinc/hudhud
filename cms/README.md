# Hudhud CMS

Panel admin (Vite + React + TypeScript) untuk Worker `backend/`:

- **Koordinat Mushaf**: tampilkan gambar halaman (Madinah / Standar Indonesia / Tajwid), gambar kotak sorot per baris dan kotak penanda ayat, simpan sebagai draf lalu terbitkan. Koordinat dalam per mille `[atas, kiri, bawah, kanan]`, disimpan di D1 `mushaf_ayah_coordinates` lewat `/api/v1/cms/mushaf/*`. Hanya yang berstatus terbit dibaca app.
- **Terjemahan**: Al-Qur'an (`ayat_terjemahan`), Hadits (`hadits_terjemahan`), Doa/Dzikir/Tasbih/Artikel/bab & tema hadits (`konten_terjemahan`) dan Kisah (`kisah_terjemahan`), per bahasa, dengan penambahan bahasa baru (kode ISO). Kolom kosong = hapus (app kembali ke Indonesia). Endpoint: `/api/v1/cms/terjemahan/*`.

- **Tajwid**: verifikasi dan koreksi hukum tajwid per ayat (blok huruf pada teks Arab, pilih hukum, simpan; tandai "terverifikasi" + catatan; progres per surah) dan ubah warna terang/gelap, judul, deskripsi id/en, serta aktif/nonaktif tiap hukum. Disimpan di D1 `tajwid_ayat` / `tajwid_hukum` lewat `/api/v1/cms/tajwid/*`; app membaca `GET /quran/tajwid/*` jadi perubahan tampil tanpa update app. Anotasi awal dibuat mesin Dart (sumber `mesin`), yang diedit berubah jadi `manual`.
- **Semua data**: CRUD generik untuk seluruh tabel D1 (daftar dengan cari, filter kolom, urut, paginasi; form tambah/edit dengan validasi tipe dan kolom wajib; hapus dengan konfirmasi). Membaca metadata tabel (`sqlite_master` + `PRAGMA table_info`), jadi tabel baru otomatis tercakup. Endpoint: `/api/v1/cms/data/*`. Tabel akun/progres (`users`, `user_progress`, `user_days`, `league_members`) baca-saja; `fcm_tokens` dan tabel internal disembunyikan; kolom bernama password/token/secret/hash tidak pernah dikirim atau diubah.
- **Cache edge**: setiap perubahan lewat `/cms/*` menaikkan `cms_meta.cache_epoch` (migrasi 0017) yang dipakai di kunci cache edge `/quran`, jadi edit langsung tampil (isolate lain paling lama 5 detik).

## Menjalankan

```bash
cd cms && npm ci && npm run dev      # http://localhost:5173/fe/cms/
```

Layar masuk meminta URL API (default Worker produksi) dan **token admin**. Untuk Worker lokal: `cd backend`, buat `.dev.vars` berisi `CMS_ADMIN_TOKEN=rahasia`, jalankan `npm run dev`, lalu isi API `http://localhost:8787/api/v1` dan token `rahasia`.

## Autentikasi

Semua `/cms/*` ada di balik `dashboardAdminAuth`: bearer sama dengan secret Worker `CMS_ADMIN_TOKEN` (dibandingkan waktu-tetap), atau token dashboard-admin lama (divalidasi ke `DASHBOARD_ADMIN_PROFILE_URL`). Token disimpan di `localStorage` browser admin dan tidak pernah ada di build.

Mengisi secret produksi: tambah GitHub secret `CMS_ADMIN_TOKEN` (nilai acak panjang, mis. `openssl rand -base64 32`); `deploy-backend.yml` menyinkronkannya ke Worker pada deploy berikutnya. Atau langsung: `cd backend && npx wrangler secret put CMS_ADMIN_TOKEN`.

## Hosting (satu Worker)

CMS disajikan Worker yang sama dengan API di **`/fe/cms/`** (Workers Static Assets, `[assets]` di `backend/wrangler.toml`, tanpa Cloudflare Pages). `npm run build` di `cms/` menulis ke `backend/cms-assets/fe/cms` (folder di-gitignore). Berkas yang cocok dilayani langsung; `/api/*`, `/media/*` dan route Worker lain tidak terganggu, dan path lain di bawah `/fe/cms/` jatuh ke `index.html`.

- **Produksi**: `deploy-backend.yml` menjalankan `npm run cms:build` sebelum `wrangler deploy`, jadi push ke `main` yang menyentuh `backend/**` atau `cms/**` men-deploy API dan CMS bersama. Buka `https://<worker>/fe/cms/`; kolom API terisi otomatis dengan origin yang sama.
- **Lokal tanpa CMS dev server**: `cd backend && npm run cms:build && npm run dev`, lalu http://localhost:8787/fe/cms/ (isi token dari `.dev.vars`). Wrangler butuh folder `cms-assets` ada, jadi jalankan `cms:build` sekali sebelum `npm run dev`.

Login tetap memakai token (`CMS_ADMIN_TOKEN`). Sebaiknya batasi akses `/fe/cms` lewat Cloudflare Access bila CMS dipakai banyak orang.
