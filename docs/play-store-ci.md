# Rilis otomatis ke Play Store

Workflow: `.github/workflows/release-android.yml`. Jalan saat tag `v*` didorong, atau manual (Actions → Release Android → Run workflow, pilih track). Urutannya: `flutter analyze`, `flutter test`, build AAB bertanda tangan, upload ke track **internal** (default). `versionName` diambil dari `pubspec.yaml`, `versionCode` = `1000 + nomor run` (selalu naik).

Rilis: ubah `version:` di `pubspec.yaml`, commit, lalu `git tag v0.0.2 && git push origin v0.0.2`.

## Yang harus Gin kerjakan sendiri

### 1. Buat keystore upload (sekali, simpan aman, jangan commit)
```bash
keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
base64 -i upload.jks | pbcopy   # macOS; Linux: base64 -w0 upload.jks
```
Cadangkan `upload.jks` dan passwordnya di password manager. Disarankan memakai Play App Signing (Play yang memegang kunci rilis, kunci ini hanya kunci upload).

Untuk build lokal, buat `android/key.properties` (sudah di-.gitignore):
```
storeFile=/path/ke/upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

### 2. Service account Play Console
1. Google Cloud Console → pilih/buat project → IAM & Admin → Service Accounts → buat akun, lalu Keys → Add key → JSON.
2. Aktifkan **Google Play Android Developer API** di project yang sama.
3. Play Console → Users and permissions → Invite new users → email service account → beri izin aplikasi Hudhud: *Release to testing tracks* (dan *Release apps to production* bila perlu).

### 3. Upload AAB pertama secara manual
Play API hanya bisa mengunggah ke aplikasi yang sudah punya rilis pertama. Buat aplikasi `com.gintekno.hudhud` di Play Console, isi data wajib, build `flutter build appbundle --release` dengan keystore di atas, unggah ke Internal testing, dan aktifkan Play App Signing. Setelah itu workflow bisa dipakai.

### 4. Secret GitHub (Settings → Secrets and variables → Actions)
| Secret | Isi |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | hasil base64 `upload.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | password keystore |
| `ANDROID_KEY_ALIAS` | alias (mis. `upload`) |
| `ANDROID_KEY_PASSWORD` | password kunci |
| `PLAY_SERVICE_ACCOUNT_JSON` | isi file JSON service account |
| `GOOGLE_SERVER_CLIENT_ID` | (tidak dipakai lagi; web client ada di kode) |
| `GOOGLE_SERVICES_JSON` | isi `google-services.json` (opsional, lihat di bawah) |

### 5. Login Google untuk paket baru
Paket `com.gintekno.hudhud` harus didaftarkan sebagai app Android di Firebase project, dengan SHA-1 **upload key** dan SHA-1 **app signing key** dari Play Console (Setup → App signing). Unduh `google-services.json` baru; jangan commit (sudah di-.gitignore), isi ke secret `GOOGLE_SERVICES_JSON`. Tanpa SHA-1 yang tepat, login Google gagal di build Play. Pastikan juga client ID web ada di var Worker `GOOGLE_CLIENT_IDS`.

## Catatan
- Tanpa keystore (dev lokal), build release memakai kunci debug, jadi `flutter run --release` tetap jalan.
- `deploy-backend.yml` tidak disentuh; workflow ini hanya jalan pada tag `v*` atau manual.
