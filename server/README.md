# Server Stream Ell & Ubill (penyalur ala Rave)

Server kecil ini yang mengambil stream YouTube di sisi server (pakai yt-dlp),
lalu menyalurkannya ke HP lewat server ini juga. HP tidak lagi ditolak
YouTube (403), karena pengambilan stream dilakukan dari IP server.

Aplikasi akan memakai server ini **hanya bila** URL server diisi di aplikasi:
**Pengaturan → Server stream → URL server + Token → Simpan**.
Bila URL dikosongkan, aplikasi kembali ke extractor langsung dari HP.

## Deploy di Render (gratis, paling mudah untuk pemula)

1. Buka https://render.com → **Sign up** (bisa pakai akun GitHub, gratis).
2. Di dashboard Render: **New +** → **Web Service**.
3. Hubungkan repo GitHub `valxa-ganteng/ell-ubill` bila diminta.
4. Isi form:
   - **Name**: bebas, misalnya `ell-ubill-stream` (menentukan alamatmu).
   - **Root Directory**: `server`
   - **Runtime**: Docker (Render biasanya memilih otomatis dari `Dockerfile`).
   - **Instance Type / Plan**: Free.
5. Bagian **Environment**: tambah variabel
   - Key: `ELL_TOKEN`
   - Value: `ellubill-stream`
   (harus sama dengan Token di aplikasi — bawaan aplikasi memang `ellubill-stream`).
6. Klik **Create Web Service**. Tunggu sampai statusnya **Live** (beberapa menit).
7. Alamat servermu akan seperti `https://ell-ubill-stream.onrender.com`.
   Buka alamat itu di browser HP/komputer — harus muncul
   `{"ok": true, "service": "ell-ubill-stream"}`. Itu tanda server hidup.

## Isi alamat di aplikasi

1. Buka aplikasi Ell & Ubill → masuk ruang nonton sebuah video YouTube.
2. Tekan tengah video sampai pil kontrol muncul → ikon **gerigi** kanan atas.
3. Ketuk **Server stream**.
4. **URL server**: tempel alamat dari Render, contoh
   `https://ell-ubill-stream.onrender.com`
   **Token**: `ellubill-stream`
5. **Simpan**. Video akan dimuat ulang lewat server.
6. Strip diagnostik di bawah video harus tertulis
   **"Mode: Stream via server"**. Kalau tertulis "Error: server …",
   berarti alamat/token belum cocok — periksa lagi langkah 4–5 di atas.

## Catatan penting

- **Plan gratis Render tidur** setelah ~15 menit tidak dipakai. Permintaan
  pertama setelah tidur bisa lambat (±50 detik). Sabar saja, lalu coba lagi.
- **Bandwidth server ikut terpakai** setiap menonton (video disalurkan
  lewat server). Plan gratis ada batasnya; untuk berdua biasanya cukup,
  tapi pantau pemakaian di dashboard Render.
- **yt-dlp harus diperbarui berkala** karena YouTube sering mengubah
  sistemnya. Cara memperbarui: di Render, **Manual Deploy → Deploy latest
  commit**. Lakukan bila tiba-tiba semua video gagal dari server.
- Token yang sama ada di dalam APK. APK ini dibagikan hanya untuk berdua;
  jangan sebar APK/token ke publik. Kalau mau ganti token: ubah
  `ELL_TOKEN` di Render **dan** isian Token di aplikasi.
- Server ini hanya menyalurkan stream untuk aplikasi pribadi Ell & Ubill.

## Jalankan di komputer sendiri (tes lokal)

```bash
cd server
pip install -r requirements.txt
ELL_TOKEN=ellubill-stream python3 app.py
# buka http://localhost:8000/
```
