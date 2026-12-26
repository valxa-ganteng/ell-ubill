# ell-ubill
## Tab Nonton: nobar semua platform via WebView + Firebase Realtime Database

Ketuk kartu platform (YouTube, Netflix, Prime Video, Disney+, HBO Max,
Crunchyroll, Twitch, SoundCloud, X, Google Drive, Google Photos, WEB) ->
halaman web resminya langsung terbuka **di dalam aplikasi** (login seperti
biasa, sesi tersimpan). Begitu halaman video terdeteksi, tombol melayang
**Tonton Bareng** muncul dan membuka Ruang Nobar: video diputar di WebView
yang sama, posisi play/pause/seek tersinkron realtime ke pasangan lewat
Firebase Realtime Database, dan ada live chat di bawahnya.

- `roomId` otomatis dari nama berdua (Tab Profil), jadi kedua akun langsung
  masuk ruang yang sama tanpa kode undangan.
- Path: `watch_rooms/{roomId}` (status + `messages`), riwayat tersimpan di
  `watch_history/{roomId}` dan daftar Riwayat lama.
- Biar video berbayar tidak layar hitam, WebView memakai user-agent Chrome
  Mobile terbaru + izin media terproteksi (DRM) diberikan otomatis.

### Firebase Realtime Database Rules (copy-paste ke Firebase Console)

Menu Firebase Console -> Realtime Database -> Rules, ganti isinya dengan:

```json
{
  "rules": {
    "watch_rooms": {
      "$roomId": {
        ".read": "auth != null",
        ".write": "auth != null",
        "messages": {
          "$msgId": {
            ".validate": "newData.hasChildren(['senderId', 'text', 'timestamp'])"
          }
        }
      }
    },
    "couples": {
      "$roomId": {
        "profile": {
          ".read": "auth != null",
          ".write": "auth != null"
        }
      }
    },
    "locations": {
      "$roomId": {
        ".read": "auth != null",
        ".write": "auth != null"
      }
    },
    "watch_history": {
      "$roomId": {
        ".read": "auth != null",
        ".write": "auth != null"
      }
    }
  }
}
```

Tanpa rules ini, nobar akan kena `permission-denied`. Project ini memakai
login Google yang sama dengan Firestore, jadi `auth != null` cukup untuk
berdua. Pastikan juga Realtime Database sudah dibuat di Firebase Console
(project yang sama dengan `google-services.json`); dependensi
`firebase-database` dipasang otomatis oleh workflow build bila belum ada.
