# Server Stream Ell & Ubill (penyalur ala Rave)

Server kecil ini yang mengambil stream YouTube di sisi server (pakai yt-dlp),
lalu menyalurkannya ke HP lewat server ini juga. HP tidak lagi ditolak
YouTube (403), karena pengambilan stream dilakukan dari IP server.

Aplikasi akan memakai server ini **hanya bila** URL server diisi di aplikasi:
**Pengaturan → Server stream → URL server + Token → Simpan**.
Bila URL dikosongkan, aplikasi kembali ke extractor langsung dari HP.

## Deploy di Railway (yang dipakai sekarang — gratis tanpa kartu)

Terbukti jalan sejak 2026-12-27: `https://ell-ubill-production.up.railway.app`

1. Buka https://railway.com → **Login** → **Continue with GitHub**
   (akun pemilik repo). Pasang aplikasi GitHub Railway untuk repo ell-ubill.
2. **+ Baru** → **GitHub Repository** → repo `valxa-ganteng/ell-ubill`,
   branch `arena/0b9e9823-ell-ubill` (**jangan `main`** — kode servernya
   ada di branch ini). Railway memakai `Dockerfile` root repo otomatis.
3. Token: di service → tab **Variabel** → **Baru**:
   Key `ELL_TOKEN`, Value `ellubill-stream`
   (bisa juga lewat Variabel Bersama di Pengaturan Proyek).
4. Service → **Pengaturan** → **Jaringan** → **Hasilkan Domain**
   (port 8000). Alamatnya `https://ell-ubill-production.up.railway.app`.
5. Di aplikasi: Pengaturan → Server stream → URL di atas + token
   `ellubill-stream` → Simpan. Strip harus tertulis
   **"Mode: Stream via server"**.

Catatan paket gratis Railway: $0 dengan jatah $5 pemakaian/bulan,
server tidur saat idle 5–10 menit (bangun ±30–60 detik saat dipakai),
trial awal 30 hari lalu lanjut paket gratis itu. Bila jatah habis,
server berhenti sampai siklus bulan berikutnya.

## Deploy di Koyeb (gratis, tanpa kartu — alternatif)

Koyeb punya instance gratis kecil (512 MB RAM) dan biasanya tidak meminta
kartu. Repo ini sudah disiapkan: ada `Dockerfile` di root repo yang
membangun program dari folder `server/`.

1. Buka https://koyeb.com → **Sign up** → **Continue with GitHub**
   (akun GitHub yang punya repo ell-ubill: `valxa-ganteng`).
2. Klik **Create** / **New Web Service** → **Deploy from GitHub**.
3. Pilih repo `valxa-ganteng/ell-ubill`, branch
   `arena/0b9e9823-ell-ubill`.
4. Builder: **Docker** (Dockerfile di root repo terdeteksi otomatis).
5. Instance: yang **Nano / Free** (512 MB). Region: **Frankfurt**.
6. Environment variable: Key `ELL_TOKEN`, Value `ellubill-stream`.
7. Port: `8000`. Health check (kalau diminta): `/health`.
8. Deploy. Alamatnya akan berbentuk
   `https://<nama>.koyeb.app`. Buka alamat itu — harus muncul
   `{"ok": true, "service": "ell-ubill-stream"}`.

Catatan: plan gratis Koyeb bisa meminta kartu di wilayah tertentu.
Kalau diminta kartu, berhenti dan coba region lain (Washington)
atau kabari — jangan isi kartu dulu.

## Deploy di Render (perlu kartu verifikasi $1)

Catatan 2026-12-27: Render sekarang sering meminta kartu hanya untuk
verifikasi anti-penyalahgunaan walau paketnya $0 (authorization $1
sementara yang langsung kembali). Tanpa kartu, pembuatan service
bisa diblokir. Kalau kamu punya kartu, cara di bawah tetap berlaku.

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
