# Hudhud CMS

Panel admin (Vite + React + TypeScript) untuk Worker `backend/`:

- **Koordinat Mushaf**: tampilkan gambar halaman (Madinah / Standar Indonesia / Tajwid), gambar kotak sorot per baris dan kotak penanda ayat, simpan sebagai draf lalu terbitkan. Koordinat dalam per mille `[atas, kiri, bawah, kanan]`, disimpan di D1 `mushaf_ayah_coordinates` lewat `/api/v1/cms/mushaf/*`. Hanya yang berstatus terbit dibaca app.
- **Terjemahan**: Al-Qur'an (`ayat_terjemahan`), Hadits (`hadits_terjemahan`), Doa/Dzikir/Tasbih/Artikel/bab & tema hadits (`konten_terjemahan`) dan Kisah (`kisah_terjemahan`), per bahasa, dengan penambahan bahasa baru (kode ISO). Kolom kosong = hapus (app kembali ke Indonesia). Endpoint: `/api/v1/cms/terjemahan/*`.

- **Semua data**: CRUD generik untuk seluruh tabel D1 (daftar dengan cari, filter kolom, urut, paginasi; form tambah/edit dengan validasi tipe dan kolom wajib; hapus dengan konfirmasi). Membaca metadata tabel (`sqlite_master` + `PRAGMA table_info`), jadi tabel baru otomatis tercakup. Endpoint: `/api/v1/cms/data/*`. Tabel akun/progres (`users`, `user_progress`, `user_days`, `league_members`) baca-saja; `fcm_tokens` dan tabel internal disembunyikan; kolom bernama password/token/secret/hash tidak pernah dikirim atau diubah.
- **Cache edge**: setiap perubahan lewat `/cms/*` menaikkan `cms_meta.cache_epoch` (migrasi 0017) yang dipakai di kunci cache edge `/quran`, jadi edit langsung tampil (isolate lain paling lama 5 detik).

## Menjalankan

```bash
cd cms && npm ci && npm run dev      # http://localhost:5173
```

Layar masuk meminta URL API (default Worker produksi) dan **token admin**. Untuk Worker lokal: `cd backend`, buat `.dev.vars` berisi `CMS_ADMIN_TOKEN=rahasia`, jalankan `npm run dev`, lalu isi API `http://localhost:8787/api/v1` dan token `rahasia`.

## Autentikasi

Semua `/cms/*` ada di balik `dashboardAdminAuth`: bearer sama dengan secret Worker `CMS_ADMIN_TOKEN` (dibandingkan waktu-tetap), atau token dashboard-admin lama (divalidasi ke `DASHBOARD_ADMIN_PROFILE_URL`). Token disimpan di `localStorage` browser admin dan tidak pernah ada di build.

Mengisi secret produksi: tambah GitHub secret `CMS_ADMIN_TOKEN` (nilai acak panjang, mis. `openssl rand -base64 32`); `deploy-backend.yml` menyinkronkannya ke Worker pada deploy berikutnya. Atau langsung: `cd backend && npx wrangler secret put CMS_ADMIN_TOKEN`.

## Hosting (Cloudflare Pages)

`npm run build` menghasilkan `cms/dist` (statis; `public/_redirects` untuk SPA). Opsi paling sederhana:

- Workflow manual `deploy-cms.yml` (Actions → Deploy CMS → Run) mengunggah ke project Pages `hudhud-cms` (token Cloudflare perlu izin *Pages: Edit*), atau
- Dashboard Cloudflare → Workers & Pages → Create → Pages → connect repo, root directory `cms`, build command `npm run build`, output `dist`.

Worker mengizinkan CORS dari semua origin dan setiap endpoint CMS tetap butuh token, jadi domain Pages tidak perlu didaftarkan. Sebaiknya batasi aksesnya lewat Cloudflare Access bila CMS dipakai banyak orang.
