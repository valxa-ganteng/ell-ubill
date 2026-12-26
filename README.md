# Ell & Ubill — Nonton Berdua

Aplikasi Android privat untuk dua orang. Ruang dibuat dengan kode acak, maksimal dua peserta, dan mendukung pemutaran YouTube atau tautan langsung HTTPS (MP4/HLS), chat, undangan, serta suara WebRTC.

## Menjalankan

```bash
flutter pub get
flutter test
flutter analyze
flutter build apk --release
```

Konfigurasi Android dibuat otomatis oleh workflow GitHub Actions. Untuk build lokal, jalankan `flutter create --platforms=android --project-name ell_ubill .`, lalu `python3 scripts/siapkan_android.py` dan letakkan `google-services.json` milik proyek Firebase di `android/app/`.

## Firebase

- Aktifkan Authentication Anonymous (atau Google sebagai fallback) dan Cloud Firestore.
- Terapkan `firestore.rules` pada proyek Firebase yang sama dengan `google-services.json`.
- Ruang, chat, presence, dan sinyal WebRTC disimpan di Firestore. Aturan membatasi setiap ruang ke dua anggota dan mencegah daftar ruang publik.
- STUN publik dipakai secara default. Untuk jaringan yang memerlukan relay, build dapat menerima `TURN_URL`, `TURN_USERNAME`, dan `TURN_PASSWORD` melalui `--dart-define`.

## Catatan pemutaran

YouTube memakai pemutar resmi IFrame. Video yang menonaktifkan embed, dibatasi usia, atau dibatasi wilayah mungkin tidak bisa diputar. Netflix, Disney+, dan Prime tidak diintegrasikan; tautan biasa dari layanan tersebut tidak diputar atau disinkronkan.

## Undangan

Bagikan kode 10 karakter atau tautan `ellubill://room/<kode>`. Jika tautan tidak terbuka otomatis, pasangan bisa memilih **Gabung dengan kode** di aplikasi.
