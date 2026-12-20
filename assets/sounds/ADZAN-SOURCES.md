# Sumber suara adzan

Suara adzan dipakai di dua tempat: pratinjau di Pengaturan Adzan (`assets/sounds/*.mp3`)
dan suara notifikasi (`android/app/src/main/res/raw/*.ogg`, `ios/Runner/*.caf`).
Berkas notifikasi dibuat dari rekaman yang sama dengan ffmpeg: hening di awal dan akhir
dipangkas, kenyaringan diratakan ke -14 LUFS, mono. iOS hanya memutar suara notifikasi
maksimal 30 detik, jadi berkas `.caf` berisi potongan awal adzan dengan fade-out.

| Berkas | Isi | Sumber | Lisensi |
| --- | --- | --- | --- |
| `assets/sounds/adzan.mp3`, `res/raw/adzan.ogg` (84 dtk), `ios/Runner/adzan.caf` (27 dtk) | Adzan lengkap, dilantunkan Aaqib Azeez | Wikimedia Commons, [File:The Adhan - Muslim Call to Prayer - Aaqib Azeez.mp3](https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3), diunggah oleh Atcovi ("Own work") | CC0 1.0 (domain publik). Atribusi tidak wajib, tetapi tetap dicantumkan di sini. |
| `assets/sounds/adzan_subuh.mp3`, `res/raw/adzan_subuh.ogg` (185 dtk), `ios/Runner/adzan_subuh.caf` (20 dtk) | Adzan Subuh dengan "Ash-shalatu khairum minan naum" | Berkas warisan aplikasi Marbot (commit `1853568`, Feb 2024). **Sumber dan lisensi belum tercatat.** | **Belum jelas.** Ganti dengan rekaman berlisensi bebas sebelum rilis publik, atau catat izin dari pemilik rekaman di sini. Kandidat: [Eid al-Fitr Fajr azan at Malmö Mosque](https://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malm%C3%B6_Mosque_-_19_August_2012.webm), CC BY 3.0, Islamic Center Malmö (wajib atribusi). |

Aturan: hanya tambahkan rekaman yang lisensinya mengizinkan didistribusikan di dalam aplikasi
(CC0, CC BY, CC BY-SA, atau izin tertulis), dan catat sumber, pengunggah, serta lisensinya di tabel ini.
Lisensi CC BY / CC BY-SA juga wajib ditampilkan di layar Tentang atau Lisensi aplikasi.
