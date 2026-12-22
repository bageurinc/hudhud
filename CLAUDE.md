# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

**Hudhud** (Dart package `masjid_app`) — gamified Islamic daily companion app (Al-Qur'an, waktu sholat & adzan, Hadits, Doa, Dzikir, Liga XP) with an international vision, rebranded from the legacy single-mosque app "Marbot". Riverpod + GoRouter + Firebase, backed by a Cloudflare Worker in `backend/`. Flutter managed via FVM (`.fvmrc`, channel `stable`) — **ALWAYS use FVM (`fvm flutter ...`, `fvm dart ...`)**; never invoke a global Flutter SDK directly here.

The Flutter app lives at the repository root (there is no `marbot/` subfolder). Every import is `package:masjid_app/...`. Android `applicationId`/`namespace`: `com.gintekno.hudhud` (`android/app/build.gradle.kts`). There is no Xcode project in the repo yet (`ios/` holds only `Runner/` resources); generate it with `fvm flutter create --platforms=ios .` before an iOS build.

Design reference: Stitch project https://stitch.withgoogle.com/projects/3548704855569719006 (exports in the project files under `stitch/`, side-by-side comparisons under `screenshots/`).

## Commands

```bash
fvm flutter pub get
fvm flutter run                  # API = production Worker by default
fvm flutter analyze              # 0 errors, 0 warnings (infos only)
fvm flutter test                 # 134 tests in test/, all passing
fvm flutter build apk --release  # needs android/key.properties

# Screenshot a screen to compare with Stitch (writes tool/screenshots/out/)
fvm flutter test tool/screenshots/<name>_test.dart

# Backend
cd backend && npm ci && npm run dev   # wrangler dev on :8787
fvm flutter run --dart-define=API_BASE_URL=http://<host>:8787/api/v1
```

## Working rules (from the project owner)

- Gin works alone: no pull requests. Commit and push straight to `main`; run `fvm flutter test` (and `analyze`) before pushing.
- UI: after finishing each page, run the app, screenshot it and compare side by side with the same Stitch screen; fix layout, colour, font, size, icon and text differences before the next page, and include the comparison when reporting.
- Backend: every schema change ships a D1 migration in `backend/migrations/`. Test new endpoints with `wrangler dev` before pushing. After pushing, watch the `deploy-backend.yml` run to the end and check the changed endpoints on the production Worker.

## Architecture

### State + navigation
- **Riverpod** `flutter_riverpod` — `ProviderScope` in `main.dart`. Pages are `ConsumerWidget` / `ConsumerStatefulWidget`; local widget state stays in `State`, server state lives in providers.
- **GoRouter** — `MaterialApp.router`, `routerProvider` in `lib/core/router/app_router.dart`. All routes are **flat** (no nested children). `AppRoutes` holds every path as a `static const String`; params via `.replaceFirst(':id', value)` or query params.
- Splash: native splash (`flutter_native_splash` in `pubspec.yaml`, Android incl. 12+, iOS, web) and `SplashscreenPage` (`/splash`) show the same 160 dp mascot badge `assets/img/splash/splash_badge.png` at the screen centre on `#FFF8F6`, so the hand-off doesn't jump; the page then fades in the name, tagline and a 3D progress pill. Badge images are generated from `assets/img/hudhud/midday.png`; after changing them run `fvm dart run flutter_native_splash:create` (it stops at the missing `ios/Runner/Info.plist` after writing the iOS images, so run web separately if needed).
- Auth gate: `redirect` in `routerProvider` watches `authNotifierProvider` (`lib/providers/auth_provider.dart`) and `PreferencesService.onboardingCompleted`; `/splash` and `/onboard` are always allowed. Onboarding and Masuk/Daftar follow the Stitch auth screens (`lib/pages/onboarding/`, `lib/pages/auth/`).

### Bottom navigation: 5 tabs (`HomePage`, `lib/pages/home/home_page.dart`, `HudhudBottomNav`)
1. **Beranda** `DashboardPage` — prayer countdown, Hudhud companion by time of day (`lib/core/companion/`), Quran journey, menu grid, articles, daily doa.
2. **Al-Qur'an** `AlquranPage` (`lib/pages/quran/new_quran/`) — tilawah target, last read, Surah/Juz/Mushaf/Bookmark, verse search (`QuranVerseSearchSheet`: whole Qur'an via `quranSearchProvider` → `GET /quran/search`, 20 per page loaded on scroll, optional surah filter; Arabic letters are matched locally inside the chosen surah ignoring harakat; strings in `assets/i18n/*/quran_search.json`).
   - `BacaSurahPage` `/quran/baca/:id?ayat=` → `TilawahSelesaiPage` `/quran/selesai`; progress in `tilawahProvider`. Long-press an ayat to save it.
   - Mushaf: two image editions in the Stitch Mushaf layout, both 604 pages on the shared `Mushaf` mapping (`lib/core/quran/mushaf*.dart`, drives audio, tafsir, bookmarks, XP and the shared last page `kMushafLastPage`): `MushafEdition.indonesia` = **Mushaf Standar Indonesia** (images from the Marbot era, copied into R2 `mushaf/indonesia/NNN.webp` and `mushaf/tajwid/NNN.webp` (migration `0018`; the old `nos.wjv-1.neo.id` host is no longer used, and a backend test fails if a seed or migration mentions it), source not recorded, kept on the owner's decision; the official LPMQ master needs a request + tashih, postponed by the owner, drafts in project files `lpmq/`) and `MushafEdition.madinah` = **Mushaf Madinah KFGQPC**, rendered from KFGQPC's official page fonts by `backend/tools/mushaf_madinah` (workflow `mushaf-madinah-r2.yml`) into R2 `mushaf/madinah/NNN.webp` (font licence: free to use and distribute, no sale, no modification). `MushafStandarPage` (`/quran/mushaf?hal=&mode=madinah`, `lib/pages/quran/mushaf/mushaf_page.dart`) wraps `MushafPage(images:, edition:, onEdition:)`; the Madinah/Indonesia pills in the bottom panel switch edition on the same page. Per-ayah tap: Madinah pages carry per-ayah boxes in D1 `mushaf_ayah_coordinates` (per mille `[top,left,bottom,right]`, generated by the renderer's `coords/NNN.json` and `coords_sql.py`, loaded by workflow `mushaf-madinah-r2.yml` with `coords_only=true`); `_ImageSheet` overlays them (`quranPageAyahsProvider`) and a tap opens `showMushafAyatSheet` (Arabic, translation in the active language, copy, share, bookmark, tafsir). Indonesia/Tajwid scans have no coordinates. `/quran/perpage/madinah` goes to the Madinah edition; `/quran/perpage` and `/quran/perpage/tajwid` to Indonesia. The text mushaf (`MushafPage` without images) stays in code.
   - `TafsirPage` `/quran/tafsir/:surah/:ayah` (Tafsir Kemenag, +5 XP per ayat), `TersimpanPage` `/tersimpan` (saved Ayat/Doa/Hadits; labels & notes in `AyatBookmarkMetaStore`).
3. **Ibadah** `IbadahPage` (`lib/pages/ibadah/`) — sholat checklist, dzikir pagi/petang, and entries to Doa Harian `/doa`, Dzikir `/dzikir`, Tasbih `/tasbih`, Kiblat `/kiblat`, Masjid Terdekat `/cari-masjid`, Hadits `/hadits`, Kisah `/kisah`, Pengaturan Adzan `/pengaturan/adzan`.
   - `HaditsPage` `/hadits` follows Stitch "Hudhud - Hadits": Hadits Hari Ini (Arba'in no. `arbainNoForDay`, quote/grade helpers in `lib/pages/hadits/hadits_hari_ini.dart`, "Sudah dibaca" completes the `hadits` mission, +10 XP), Lanjutkan (latest hadits history), Kutubus Sittah grid + Arbain card (progress = hadits read in history), Tema Populer, Kitab Lainnya.
   - Screens without a Stitch design (Edit Profil `/akun/edit`, Pengaturan Umum `/pengaturan/umum`, Artikel `/artikel`, `/artikel/:id`) use the same tokens: `IbadahTopBar`, `PlayCard`/`TactileCard`, `PlayButton`, `HSwitch`, `PlayField` (`lib/components/play_field.dart`).
4. **Liga** `LigaPage` (`lib/pages/liga/`) — weekly league from `leagueProvider`; Lencana `/liga/lencana`, Tantangan `/liga/tantangan`.
5. **Akun** `AkunPage` (`lib/pages/akun/`) — profile + league tier/level, stats grid, weekly XP chart (`akunStatsProvider`), invite friends, settings list, logout.

### Providers (`lib/providers/`)
`api_providers.dart` exposes `apiClientProvider`; most providers are `FutureProvider` / `FutureProvider.family` that watch it and return `[]` or an empty model on failure (pages render placeholders). Family params that need value equality are small classes with `==`/`hashCode` (e.g. `DoaListParams`, `HaditsBabParams`).

### Network (`lib/core/network/`)
- `ApiClient` — Dio wrapper (`get`/`post`, optional `queryParameters` and `fromJson`), bearer token from `PreferencesService.token`. Returns `ApiResponse<T>`; throws the `AppException` hierarchy.
- `ApiEndpoints` — every path as a `static const String`; `baseUrl` is `String.fromEnvironment('API_BASE_URL', defaultValue: 'https://hud2.bageur-inc.workers.dev/api/v1')`.

### Backend (`backend/`, Cloudflare Worker + D1 + R2, Hono)
- Routes under `/api/v1` (`backend/src/index.ts`): `/waktusolat`, `/quran` (surah list with spelling-tolerant `search`, `surah/:id`, `surah/:id/:ayah`, `search?q=` verse search in terjemahan/latin or `2:255`, `juz` + `juz/:id` with start/end, `random-surah`, `tafsir/:surah/:ayah`; GETs cached a day at the edge, D1 errors answer 500 instead of empty data), `/mushaf` (`/:mode/pages`; a relative `image_url` such as `/media/mushaf/madinah/001.webp` is answered with the Worker origin), `/doa` (category, list, detail, dzikir), `/hadits`, `/artikel`, `/kisah`, `/profile` (PUT `/:id` and POST `/photo` need the owner's JWT; POST `/` = Google login), `/auth` (login/register/google, JWT), `/progress` (GET/PUT, JWT), `/league`, `/event`, `/notif` (broadcasts with `user_id` NULL plus the JWT owner's own), `/fcm`, plus `/cms/*` for doa, artikel, kisah and mushaf (all behind `dashboardAdminAuth`, never the user JWT); `/media/*` streams from R2 (avatars under `avatar/`).
- Auth: user JWT (HS256, `JWT_SECRET`) only for user routes. Google login verifies the ID token against Google's keys; `aud` must be in the Worker var `GOOGLE_CLIENT_IDS` (comma-separated), and the app needs `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>`. Without them Google login answers 503 / shows "belum tersedia". Register never sets a password on an existing (Google) account.
- `/waktusolat` uses the `adhan` package with the same settings as the app (Singapore/MUIS, Shafi'i); `tz` = IANA zone (fallback WIB/WITA/WIT from longitude); `/kalender` honours `month`/`year`.
- Tafsir Kemenag is fetched per surah on first request (pinned `rioastamal/quran-json` commit) and rewritten whole in one batch whenever D1 holds fewer rows than the surah's ayat.
- **CMS** (`cms/`, Vite + React + TS, lihat `cms/README.md`): editor koordinat mushaf + editor terjemahan multi bahasa untuk `/cms/mushaf/*` dan `/cms/terjemahan/*`. Auth `/cms/*` = secret Worker `CMS_ADMIN_TOKEN` atau token dashboard-admin. Tab "Semua data" = CRUD generik `/cms/data/*` untuk semua tabel D1 (users/progres baca-saja, `fcm_tokens` tersembunyi, kolom password/token/secret/hash disaring). Setiap tulis `/cms/*` yang berhasil menaikkan `cms_meta.cache_epoch` (migrasi 0017), yang masuk ke kunci cache edge `/quran` (`helpers/cache.ts`). Hosting: Worker yang sama di `/fe/cms/` (Workers Static Assets, `[assets]` di `wrangler.toml`; `npm run cms:build` mengisi `backend/cms-assets`, dijalankan CI sebelum `wrangler deploy`).
- Tests: `cd backend && npm test` (vitest, D1 faked on `node:sqlite` in `test/d1.ts`).
- Removed for good: live stream, kajian live/slider, sahabat muazin, transaksi/invoice, sedekah, ruangan.
- Schema: `backend/schema.sql` + incremental migrations `backend/migrations/000N_*.sql` (latest `0016_doa_bahasa.sql`; `schema.sql` is the pre-migration base, so a new column goes in a migration only). Seeds in `backend/seeds/`, import scripts in `backend/tools/`.
- **Auto deploy**: a push to `main` that touches `backend/**` runs `.github/workflows/deploy-backend.yml`: typecheck + dry-run build + migrations on an empty local DB, then `d1 migrations apply --remote`, `wrangler deploy`, sync `JWT_SECRET`, and `tools/smoke_test.sh` against the production Worker. Secrets: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `JWT_SECRET`.

### Gamification (`lib/core/gamification/`)
- XP, streak, missions and prayers are stored locally per day (`DailyProgressNotifier`, keys `hh_*_<yyyy-mm-dd>`); `ProgressSync` (`progressSyncProvider`, watched by `HomePage`) pulls `GET /progress` once per login and merges (max/union), then pushes `PUT /progress` a few seconds after each change. Guests (no JWT) stay local-only.
- `leagueProvider` reads `GET /league` (cached in prefs for offline). Badges (`badges.dart`) and weekly challenges (`challenges.dart`) are computed from local day history.

### Adzan & notifications (`lib/core/notifications/`)
- `AdzanScheduler` schedules local notifications from the day's prayer times (`flutter_local_notifications`, exact alarms with inexact fallback). `AdzanTone.of(settings, prayer)` picks the sound per prayer from the Pengaturan Adzan modes: **Adzan** (real adzan audio), **Bunyi** (system sound), **Senyap** (off); Subuh uses the Subuh adzan when "Adzan Subuh khusus" is on.
- Android channel sounds are fixed once created, so each sound has its own channel: `adzan_voice_v1` (`res/raw/adzan.ogg`), `adzan_subuh_voice_v1` (`res/raw/adzan_subuh.ogg`), `adzan_daily_channel` (system sound, reminders and Bunyi). To change a sound, add a new channel id. `res/raw/keep.xml` stops release shrinking from dropping them.
- iOS plays at most 30 s, so `ios/Runner/adzan*.caf` hold the opening of each adzan; add them to the Runner target once the Xcode project exists.
- Source, licence and attribution of each adzan recording are in `assets/sounds/ADZAN-SOURCES.md` (main adzan: CC0; Subuh adzan: legacy file, licence not yet recorded, replace before public release). Only add audio whose licence allows redistribution in an app, and record it there.

### Bahasa / i18n (`lib/core/i18n/i18n.dart`, `assets/i18n/`)
- UI text lives in JSON only: one folder per language (`assets/i18n/id/`, `assets/i18n/en/`), one file per module (`common`, `nav`, `language`, `akun`, `beranda`, `ibadah`, `pengaturan`, `liga`, `quran`, `quran_search`, `amalan` = Doa/Dzikir/Tasbih/Kiblat/Masjid/Imsakiyah/Pengaturan Adzan, `hadits` = Hadits/Kisah, `lainnya` = auth, onboarding, splash, Edit Profil, Artikel, Notifikasi, network errors). The file name is the key prefix: `akun.json` → `akun.settings.language`. Placeholders are `{name}`.
- Use `context.t('akun.title', args: {...})` in widgets (rebuilds on language change); `t(...)` without context for toasts/models; `prayerName('Subuh')` for prayer names; `tOr(key, fallback)` when a key may not exist.
- Runtime: `easy_localization` with `ModularJsonAssetLoader` (finds every `assets/i18n/<code>/*.json` via the asset manifest), fallback `id`, choice saved in `PreferencesService.languageCode` (`hh_language`), default Indonesian. Picker: `showLanguageSheet` (`lib/components/language_sheet.dart`) from Akun → Bahasa and Pengaturan Umum → Bahasa.
- Add a language: copy `assets/i18n/id/` to `assets/i18n/<code>/`, translate, add it to `assets/i18n/languages.json`, list the folder under `flutter > assets` in `pubspec.yaml`. Add a module: add the same file to every language folder. `test/i18n_test.dart` fails when a language misses a key, a folder, or its pubspec entry.
- Tests load Indonesian from disk (`test/flutter_test_config.dart`); screenshots take `HH_LANG=en` (`tool/screenshots/flutter_test_config.dart`).
- Every screen's UI text is translated (id/en). Outside widgets use `i18n(...)` (alias of `t`, safe where a local `t` exists); `I18nRebuilder` in `MaterialApp.builder` rebuilds the tree on a language change so these update too. Const data (badges, challenges, league tiers, ayat tags, mushaf editions, Quran badges, hadits kitab names/grades) keeps its Indonesian field and exposes a getter `tOr('<module>.<group>.<id>', default)`; compare raw values (e.g. prayer labels, `'Shahih'`), translate only for display. Not translated: content data (Qur'an translation, doa/dzikir/hadits texts, hadits topics from the server), which needs licensed English sources. New UI strings go in a module, never inline.

### Storage (`lib/core/storage/`)
- `preferences_service.dart`: `shared_preferences` facade for token, onboarding status and settings.
- `bookmark_storage.dart`, `quran_reading_progress_storage.dart`: bookmarks and last read across the ayat and mushaf readers.

### Teks Al-Qur'an
- Ayat text comes from `/quran/surah/:id` (imported by `backend/tools/import_quran.mjs` from equran.id v2: Mushaf Standar Indonesia, riwayat Hafs). Never edit, strip or normalize it: every mark (incl. ruku' sign U+08D6) must render.
- Translations in any language: `?lang=<code>` (en, zh, ja, ...) on `/quran/surah/:id`, `/quran/surah/:id/:ayah` and `/quran/search` reads table `ayat_terjemahan(surah_id, nomor_ayat, lang, terjemahan)` (migration `0012`, replaces `ayat_en`; a new language = INSERT rows with a new `lang`, no schema or code change; missing rows fall back to Indonesian `ayat.terjemahan`; the app sends the active language code). Current data: English ( Saheeh International via Quran.com API v4 resource 20, footnotes stripped; licence terms to be confirmed before public release). The app sends it when the language is `en` (`quranLangProvider`). Tafsir (Kemenag) and surah-name meanings stay Indonesian.
- Hadits translations in any language: `?lang=<code>` on `/hadits/detail/:id` and `/hadits/search` joins `hadits_terjemahan(namaTabel, NoHdt, lang, isi)` (migration `0011`, replaces `hadits_en`); every row also carries `bahasa` ('id' when the requested language is missing, so the app shows an "Indonesian only" note). English: Arba'in An-Nawawi 1–42 (fawazahmed0 `eng-nawawi`) plus Kutubus Sittah and Malik matched by Arabic text from fawazahmed0 editions (translation licences unconfirmed: confirm before public release); unmatched hadits fall back to Indonesian.
- Server content in any language: `?lang=<code>` on `/doa/*` (list, detail, category, dzikir), `/artikel/*` reads `konten_terjemahan(tabel, ref_id, field, lang, isi)` (migration `0013`, overlay helper `backend/src/helpers/translate.ts`), `/kisah` reads `kisah_terjemahan(locale)`; missing rows fall back to Indonesian and `bahasa` says which language was sent. `ApiClient.get` adds `lang=<active code>` automatically for `/doa /artikel /kisah /hadits /quran`, and `apiClientProvider` watches `quranLangProvider`, so server content reloads on a language change. Hadits English for Kutubus Sittah + Malik is imported by workflow `hadits-terjemahan-en.yml` (`backend/tools/import_hadits_terjemahan_en.mjs`, matched to `hadits_konten` by Arabic text; hadits without a confident match stay Indonesian).
- Ibadah content formerly bundled in the app now lives in D1 (migration `0014`): `doa_harian` (`GET /doa/harian`), `dzikir_sesi` (`GET /doa/dzikir-sesi?waktu=`), `tasbih_frasa` (`GET /doa/tasbih`), with English in `konten_terjemahan`; hadits bab/tema names are translated the same way (`hadits_bab`, `hadits_tema`). The app loads them through `lib/providers/content_providers.dart` (`doaHarianProvider`, `dzikirSesiProvider`, `tasbihFrasaProvider`; last good response cached per language in prefs; the Indonesian const lists in `doa_harian_data.dart` / `dzikir_data.dart` / `tasbih_store.dart` are only the first-run offline fallback). Pages that read `DoaHarianData.all`, `DzikirRepository.*` or `TasbihPhrase.all` must `ref.watch` the matching provider. No content JSON remains under `assets/i18n/`.
- Doa content per language that stands alone (migration `0016`): `doa_bahasa_kategori` + `doa_bahasa` (`lang`, stable `ref`, ids unique across languages: id kategori/doa < 1000/100000, English 1000+/100000+). A language with rows there is served as-is by `/doa/category`, `/doa/list/:id`, `/doa/detail/:id`, `/doa?lang=` (no pairing with the Indonesian rows, so it can have fewer entries); other languages fall back to Indonesian + `konten_terjemahan`. `GET /doa/bahasa` lists languages and counts. English = all of Hisnul Muslim (132 chapters / 268 doa, HF `M-AI-C/hisnulmuslim`, licence unconfirmed: confirm before public release) via workflow `doa-bahasa-en.yml` (`backend/tools/import_doa_bahasa_en.mjs`). The app needs no change: it sends `lang` and uses the ids the server returns.
- All ayat text uses the official LPMQ font `LPMQ` (`assets/fonts/LPMQ-IsepMisbah.ttf`, see `LPMQ-README.txt`) via `QuranColors.arabicFont` / `arabicStyle()`. Amiri stays for doa/dzikir only.
- Tashih: Hudhud does not apply for its own Surat Tanda Tashih. It relies on the official Kemenag text (via equran.id) shown verbatim, so never alter it, and keep the attribution "Teks Al-Qur'an: Kementerian Agama RI". Background notes: https://claude.ai/artifact/MeSoYx9VMXFswhW4J56Tmm.

### UI & Theme
- Stitch design system "Hudhud" (gamified): tokens in `lib/components/hudhud_play.dart` (`HudhudPlay`) and `BerandaColors` (alias `HC`, `lib/pages/dashboard/component/beranda_widgets.dart`): white cards with 2px outline, 3D pill buttons, Nunito Sans everywhere; primary terracotta `#BD5537` (edge `#9D3E21`), background `#FFF8F6`, ink `#201A18`, teal `#006B5E`, gold `#785600`.
- Legacy palette (`AppColors`, `lib/theme.dart`, older screens): terracotta `#D06A4C`, amber `#ECA843`, sand `#FBF7F2`, charcoal `#2B2523`.
- `lib/components/partial/settings_tile.dart`: shared tile and card widgets for settings and profile screens.
- **Tema gelap**: Akun → Tema (switch Terang/Gelap; tap baris = lembar Terang/Gelap/Ikuti sistem, `lib/components/theme_sheet.dart`), disimpan di `hh_theme_mode` lewat `themeModeProvider`. Token `HudhudPlay.*`, `BerandaColors`/`HC`, `QuranColors.surfaceHighest` adalah getter yang membaca `HudhudPlay.dark`; `HudhudThemeScope` (`MaterialApp.builder`) mengisinya dari `Theme.of(context).brightness` dan membangun ulang seluruh pohon saat berganti. Jadi token ini tidak boleh dipakai di ekspresi `const`. Latar kartu pakai `HudhudPlay.surface` (bukan `Colors.white`); isi tombol/lingkaran berteks putih pakai `BerandaColors.primaryStrong`/`secondaryStrong`/`tertiaryStrong` (+ `primaryEdgeStrong`/`secondaryEdgeStrong`), yang tetap gelap di kedua tema. Warna literal `Color(0x…)` di layar lama belum ikut tema. Screenshot gelap: `HH_THEME=dark fvm flutter test tool/screenshots/...`.

## Testing & Quality Assurance
- Unit and widget tests in `test/` (27 files): settings & adzan tones (`app_settings_test`), auth/onboarding, beranda, ibadah, doa, dzikir, hadits, kisah, kiblat, location, prayer times, pagination, Quran models/search/scroll/reading progress, tilawah & mushaf mapping, gamification (XP merge, badges, challenges, league), Akun stats, day period, theme, i18n (key parity across languages).
- Screenshot harness in `tool/screenshots/` (fixtures in `tool/screenshots/fixtures/`).
- Run `fvm flutter test` and `fvm flutter analyze` before every push.
