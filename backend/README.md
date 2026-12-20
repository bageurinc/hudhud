# Masjid An-Ni'mah Backend (Cloudflare Workers + D1 + R2)

Backend modern, serverless, dan ultra-fast berbasis Cloudflare Workers dengan framework **Hono**, database relasional **Cloudflare D1 (SQLite)**, dan object storage **Cloudflare R2**.

---

## 🚀 Fitur Backend
- **Edge Performance**: Latensi milidetik global melalui edge network Cloudflare.
- **Relational D1 Database**: Skema lengkap 18 tabel (jadwal sholat, profil, surah/ayat, hadits, doa, dzikir, kajian, artikel, program sedekah, transaksi).
- **R2 Storage Streaming**: Streaming file audio murottal, quran page webp, foto artikel/kajian, dan bukti transfer pembayaran langsung dari Cloudflare R2 bucket.
- **CORS & Type-Safe**: Dibangun dengan TypeScript dan router Hono.

---

## 🛠️ Persiapan & Langkah Deploy

### 1. Install Dependencies
```bash
cd backend
npm install
```

### 2. Login ke Cloudflare
```bash
npx wrangler login
```

### 3. Buat Database Cloudflare D1
```bash
npx wrangler d1 create masjid-db
```
Salin `database_id` yang dihasilkan ke dalam file `wrangler.toml`:
```toml
[[d1_databases]]
binding = "DB"
database_name = "masjid-db"
database_id = "<PASTE_DATABASE_ID_DISINI>"
```

### 4. Eksekusi Skema Database ke D1
- **Lokal (Local dev)**:
  ```bash
  npx wrangler d1 execute masjid-db --local --file=./schema.sql
  ```
- **Produksi (Cloudflare Cloud)**:
  ```bash
  npx wrangler d1 execute masjid-db --remote --file=./schema.sql
  ```

### 5. Buat Cloudflare R2 Bucket
```bash
npx wrangler r2 bucket create masjid-media
npx wrangler r2 bucket create masjid-media-preview
```

### 6. Testing Lokal
Jalankan dev server di port lokal:
```bash
npm run dev
# Server aktif di http://localhost:8787
```

### 7. Deploy ke Cloudflare Workers
```bash
npm run deploy
```
Setelah deploy, Anda akan mendapatkan URL publik Worker (contoh: `https://marbot-api.<subdomain>.workers.dev`).

---

## 📱 Menghubungkan ke Aplikasi Flutter
Saat menjalankan aplikasi Flutter atau membuild APK:
```bash
fvm flutter run --dart-define=API_BASE_URL="https://marbot-api.<subdomain>.workers.dev/api/v1" --dart-define=MEDIA_BASE_URL="https://cdn.masjidannimah.id"
```
Atau ubah nilai default di file `lib/core/network/api_endpoints.dart`.

## Mushaf dan koordinat ayat

Metadata 3 mode mushaf dan koordinat ayat disimpan di D1. Gambar tetap di URL yang tercantum pada data halaman. Urutan entri `sequence` (1–620) berbeda dari nomor halaman `page_number` (1–604); gunakan `(mode, sequence)` sebagai identitas halaman.

Jalankan dari direktori `backend`:

```bash
npm run d1:mushaf:generate
npm run d1:mushaf:migrate:local
npm run d1:mushaf:seed:local
```

Untuk database Cloudflare, jalankan `d1:mushaf:migrate:remote` lalu `d1:mushaf:seed:remote` sebelum men-deploy Worker. Seed memakai `INSERT OR IGNORE` sehingga eksekusi ulang tidak menimpa perubahan dari CMS. Data awal berisi 620 entri pada tiap mode dan 55 koordinat Tajwid yang diterbitkan. Jangan menjalankan `schema.sql` produksi hanya untuk menambah tabel mushaf karena file itu juga memuat perubahan tabel lain.

Endpoint baca publik:

- `GET /api/v1/mushaf/:mode/pages` — metadata halaman terurut.
- `GET /api/v1/mushaf/:mode/pages/:sequence/ayahs` — hanya koordinat terbit.

Endpoint CMS mushaf memakai token login dashboard-admin. Worker memvalidasinya melalui `DASHBOARD_ADMIN_PROFILE_URL` (`/admin/auth/myprofile`), sehingga tidak memerlukan `JWT_SECRET` baru untuk modul mushaf:

- `GET /api/v1/cms/mushaf/:mode/pages`
- `GET /api/v1/cms/mushaf/:mode/pages/:sequence/ayahs` — draf dan terbit.
- `PUT /api/v1/cms/mushaf/:mode/pages/:sequence/ayahs` — simpan draf satu ayat.
- `POST /api/v1/cms/mushaf/:mode/pages/:sequence/ayahs/:surah/:ayah/publish`
- `DELETE /api/v1/cms/mushaf/:mode/pages/:sequence/ayahs/:surah/:ayah?status=draft|published`

Editor sudah terpasang di repo `BABLAST-PROD/dashboard-admin` pada route `/hudhud/mushaf` melalui portal Hudhud. `VITE_HUDHUD_API_URL` dapat dipakai untuk mengarahkan dashboard ke Worker selain URL produksi bawaan. Editor menggunakan koordinat ternormalisasi 0–1000, urutan kotak `[ymin, xmin, ymax, xmax]`. Menyimpan draf tidak mengubah data yang dilihat aplikasi sampai tombol **Terbitkan** digunakan.

## Kisah

Modul Kisah memakai tabel tersendiri dengan lima kategori dan teks terjemahan berbahasa Indonesia. Jalankan migrasi D1 terlebih dahulu, kemudian seed awal. Seed memakai `INSERT OR IGNORE` agar aman dijalankan ulang tanpa menimpa suntingan CMS.

```bash
npx wrangler d1 migrations apply masjid-db --local
npx wrangler d1 execute masjid-db --local --file=./seeds/07_kisah.sql
```

Gunakan `--remote` sebagai pengganti `--local` untuk database Cloudflare **setelah** memeriksa isi seed dan migrasinya. API aplikasi: `GET /api/v1/kisah/kategori`, `GET /api/v1/kisah?page=1&limit=10&kategori=para-nabi`, dan `GET /api/v1/kisah/:id`. Hanya kisah berstatus `published` yang dapat dibaca publik.

Editor berada di portal Hudhud dashboard admin pada `/hudhud/kisah`. API editor memakai token dashboard: `GET /api/v1/cms/kisah/kategori`, `GET/POST /api/v1/cms/kisah`, `GET/PUT /api/v1/cms/kisah/:id`, `POST /api/v1/cms/kisah/:id/publish`, dan `POST /api/v1/cms/kisah/:id/unpublish`. Penerbitan memerlukan judul, isi, rujukan, dan `editorial_reviewed: true`; waktu pemeriksaan tercatat di `reviewed_at`.

## Gamifikasi: XP, streak, dan Liga

Migrasi `0005_gamifikasi.sql` menambah tabel `user_progress`, `user_days`, dan `league_members`.
Semua endpoint di bawah wajib `Authorization: Bearer <token>` dari `/auth/login` atau `/auth/register`.

| Endpoint | Isi |
| --- | --- |
| `GET /api/v1/progress` | XP total, streak, `stats`, catatan harian 400 hari terakhir (`xp`, `missions`, `prayers`, `acts`), ringkasan Liga |
| `PUT /api/v1/progress` | Kirim keadaan lokal: `{ total_xp, streak, streak_day, stats, days: [...] }` (maks 62 hari, XP harian maks 2000) |
| `GET /api/v1/league` | Grup Liga pekan ini: tier, sisa waktu, papan peringkat (nama disingkat, tanpa email) |
| `GET /api/v1/progress/challenge/:id` | Jumlah peserta tantangan pekan ini (klien menandai lewat `stats.ch_<id>` = Senin yyyymmdd) |

Aturan Liga (`src/helpers/league.ts`): pekan Senin 00:00 WIB s.d. Minggu, XP pekanan = jumlah `user_days.xp`
pada pekan itu, grup maks 30 orang per tier. Saat pengguna masuk pekan baru, tier dihitung dari hasil pekan
terakhirnya: 7 teratas (XP > 0) naik, 5 terbawah turun bila grup berisi minimal 10 orang.
Tier: Perunggu, Perak, Emas, Safir, Berlian. Akun `@hudhud.invalid` (smoke test) tidak tampil di papan orang lain.

Uji lokal: `echo 'JWT_SECRET=dev' > .dev.vars && npx wrangler d1 migrations apply masjid-db --local && npm run dev`.

## Tafsir ayat

Migrasi `0006_tafsir.sql` menambah tabel `tafsir(surah, ayah, source, text)`. `GET /api/v1/quran/tafsir/:surah/:ayah`
mengembalikan `{ surah, ayah, tafsir: [{ source, name, kind, publisher, text }] }`. Saat satu surah pertama kali
diminta, Worker mengisi tabel dari Tafsir Kemenag (Tahlili) di `rioastamal/quran-json` (commit dipatok di
`src/helpers/tafsir.ts`), lalu permintaan berikutnya dibaca dari D1. 422 untuk nomor tidak valid, 404 bila ayat tidak ada.
