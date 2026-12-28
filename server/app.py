#!/usr/bin/env python3
"""Server stream Ell & Ubill — penyalur ala Rave.

Server ini yang mengambil stream YouTube (pakai yt-dlp) di sisi server,
lalu menyalurkannya ke HP lewat server ini juga (proxy dengan dukungan
Range untuk seek). HP tidak lagi ditolak 403 karena pengambilan stream
dilakukan dari IP server, bukan dari HP.

Menjalankan lokal:
    pip install -r requirements.txt
    ELL_TOKEN=ellubill-stream python3 app.py
Lalu buka http://localhost:8000/ untuk cek hidup.

Di hosting (Render/Railway/VPS), port dibaca dari env PORT.
"""

import base64
import hashlib
import hmac
import json
import os
import re
import threading
import time
from http.client import HTTPSConnection, HTTPConnection
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

TOKEN = os.environ.get("ELL_TOKEN", "")
SECRET = os.environ.get("ELL_SECRET", "") or TOKEN or "ell-ubill-ganti-secret"
PORT = int(os.environ.get("PORT", "8000"))
VIDEO_ID_RE = re.compile(r"^[A-Za-z0-9_-]{11}$")
UA = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)

# Cache info yt-dlp per videoId (TTL 20 menit): ganti resolusi dan
# penonton kedua tidak perlu ekstraksi ulang yang lambat. URL stream
# asli dari YouTube berlaku beberapa jam, jadi 20 menit aman.
_cache_info = {}
_cache_lock = threading.Lock()


# ---------------------------------------------------------------- token URL
def _sign(url, exp):
    msg = f"{exp}|{url}".encode()
    return hmac.new(SECRET.encode(), msg, hashlib.sha256).hexdigest()[:40]


def make_token(url):
    """Tanda tangan URL stream asli; berlaku 5 jam."""
    exp = int(time.time()) + 5 * 3600
    payload = f"{exp}|{url}".encode()
    b64 = base64.urlsafe_b64encode(payload).decode().rstrip("=")
    return f"{b64}.{_sign(url, exp)}"


def parse_token(tok):
    """Kembalikan URL asli bila tanda tangan cocok dan belum kedaluwarsa."""
    try:
        b64, sig = tok.split(".", 1)
        padded = b64 + "=" * (-len(b64) % 4)
        raw = base64.urlsafe_b64decode(padded.encode()).decode()
        exp_s, url = raw.split("|", 1)
        exp = int(exp_s)
        if exp < int(time.time()):
            return None
        if not hmac.compare_digest(_sign(url, exp), sig):
            return None
        return url
    except Exception:
        return None


# ---------------------------------------------------------------- extractor
def pick_formats(info, height=None):
    """Pilih video-only terbaik (mp4, <=1080p bila height kosong),
    audio-only terbaik, dan muxed terbaik dari info yt-dlp."""
    fmts = info.get("formats") or []
    vids = [
        f for f in fmts
        if f.get("url") and f.get("vcodec") not in (None, "none")
        and f.get("acodec") in (None, "none")
    ]
    auds = [
        f for f in fmts
        if f.get("url") and f.get("acodec") not in (None, "none")
        and f.get("vcodec") in (None, "none")
    ]
    mux = [
        f for f in fmts
        if f.get("url") and f.get("vcodec") not in (None, "none")
        and f.get("acodec") not in (None, "none")
    ]

    def vkey(f):
        return (
            0 if (f.get("vcodec") or "").startswith("av01") else 1,
            1 if f.get("ext") == "mp4" else 0,
            f.get("height") or 0,
            f.get("tbr") or 0,
        )

    vids.sort(key=vkey, reverse=True)
    auds.sort(
        key=lambda f: (
            1 if (f.get("acodec") or "").startswith("mp4a") else 0,
            1 if f.get("ext") in ("m4a", "mp4") else 0,
            f.get("abr") or f.get("tbr") or 0,
        ),
        reverse=True,
    )
    mux.sort(key=lambda f: (f.get("height") or 0, f.get("tbr") or 0), reverse=True)

    video = None
    if height:
        cand = [f for f in vids if (f.get("height") or 0) <= height]
        video = cand[0] if cand else (vids[0] if vids else None)
    elif vids:
        le1080 = [f for f in vids if (f.get("height") or 0) <= 1080]
        video = le1080[0] if le1080 else vids[0]
    audio = auds[0] if auds else None
    muxed = mux[0] if mux else None
    heights = sorted({f.get("height") for f in vids if f.get("height")}, reverse=True)
    return video, audio, muxed, heights


def resolve(video_id, height=None):
    now = time.time()
    with _cache_lock:
        ent = _cache_info.get(video_id)
        info = ent[1] if ent and ent[0] > now else None
    if info is None:
        from yt_dlp import YoutubeDL

        opts = {
            "quiet": True,
            "no_warnings": True,
            "skip_download": True,
            "noplaylist": True,
            "socket_timeout": 20,
            # Tahapan resolver ala Rave (RavePreviewResolver
            # youtubeIos): coba client iOS/Android yang memberi
            # URL file langsung lebih dulu, web terakhir.
            "extractor_args": {
                "youtube": {"player_client": ["ios", "android", "web"]}
            },
        }
        with YoutubeDL(opts) as ydl:
            info = ydl.extract_info(
                f"https://www.youtube.com/watch?v={video_id}", download=False
            )
        if info is None:
            raise RuntimeError("yt-dlp tidak mengembalikan info")
        with _cache_lock:
            if len(_cache_info) > 64:
                _cache_info.clear()
            _cache_info[video_id] = (now + 20 * 60, info)
    video, audio, muxed, heights = pick_formats(info, height)
    return info, video, audio, muxed, heights


# ------------------------------------------------------------------ feed
# Daftar video untuk layar penyelamat jelajah: beranda YouTube
# signed-out memang kosong dan halaman Trending sudah dihapus
# YouTube (2025), jadi daftar diambil dari pencarian yt-dlp
# (selalu ada hasilnya) lalu diselang-seling antar kueri.
_feed_cache = {}


def _fmt_durasi(det):
    try:
        d = int(det or 0)
    except Exception:
        return ""
    if d <= 0:
        return ""
    jam, sisa = divmod(d, 3600)
    menit, detik = divmod(sisa, 60)
    if jam:
        return f"{jam}:{menit:02d}:{detik:02d}"
    return f"{menit}:{detik:02d}"


def fetch_feed(q=None, cat=None):
    kata = (q or "").strip()
    kategori = (cat or "featured").strip().lower()
    if kategori not in ("featured", "popular", "music", "gaming", "movies"):
        kategori = "featured"
    # Kunci cache terpisah per kueri/kategori agar hasil tidak tertukar.
    kunci = ("q:" + kata.lower()) if kata else ("cat:" + kategori)
    now = time.time()
    with _cache_lock:
        ent = _feed_cache.get(kunci)
        if ent and ent[0] > now:
            return ent[1]
    from yt_dlp import YoutubeDL

    if kata:
        sumber = [f"ytsearch9:{kata}"]
        cadangan = []
    elif kategori == "music":
        sumber = [
            "ytsearch8:musik viral terbaru",
            "ytsearch8:musik trending hari ini",
        ]
        cadangan = []
    elif kategori == "gaming":
        sumber = [
            "https://www.youtube.com/gaming/trending",
            "ytsearch8:game trending terbaru",
        ]
        cadangan = []
    elif kategori == "movies":
        sumber = [
            "https://charts.youtube.com/charts/TrendingTrailers",
            "ytsearch8:trailer film terbaru",
        ]
        cadangan = []
    elif kategori == "popular":
        sumber = [
            "https://www.youtube.com/feed/trending",
            "https://charts.youtube.com/charts/TrendingVideos/RightNow",
        ]
        cadangan = ["ytsearch8:video viral hari ini"]
    else:
        # Sumber grafik resmi tanpa login (pola daftar sumber
        # Rave) lebih dulu; pencarian judul hanya cadangan bila
        # grafik tidak mengembalikan entri dari IP server.
        sumber = [
            "https://charts.youtube.com/charts/TrendingVideos/RightNow",
            "https://www.youtube.com/feed/trending",
            "https://www.youtube.com/gaming/trending",
            "https://music.youtube.com/",
        ]
        cadangan = [
            "ytsearch8:musik viral terbaru",
            "ytsearch8:dj viral terbaru",
            "ytsearch8:video viral hari ini",
        ]

    def _ambil(daftar):
        hasil = []
        for src in daftar:
            opts = {
                "quiet": True,
                "no_warnings": True,
                "skip_download": True,
                "extract_flat": True,
                "noplaylist": True,
                "playlistend": 8,
                "socket_timeout": 15,
            }
            try:
                with YoutubeDL(opts) as ydl:
                    info = ydl.extract_info(src, download=False)
            except Exception:
                continue
            rows = []
            for e in (info or {}).get("entries") or []:
                if not e:
                    continue
                vid = e.get("id") or ""
                if not VIDEO_ID_RE.match(vid):
                    continue
                rows.append({
                    "id": vid,
                    "title": e.get("title") or "Tanpa judul",
                    "channel": e.get("channel") or e.get("uploader") or "",
                    "views": e.get("view_count") or 0,
                    "durasi": _fmt_durasi(e.get("duration")),
                    "thumb": f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg",
                })
            hasil.append(rows)
        return hasil

    per = _ambil(sumber)
    if not kata and sum(len(r) for r in per) < 6:
        per += _ambil(cadangan)
    out = []
    seen = set()
    idx = 0
    while len(out) < 18:
        tambah = False
        for rows in per:
            if idx < len(rows):
                tambah = True
                r = rows[idx]
                if r["id"] not in seen:
                    seen.add(r["id"])
                    out.append(r)
                if len(out) >= 18:
                    break
        if not tambah:
            break
        idx += 1
    if out:
        with _cache_lock:
            if len(_feed_cache) > 16:
                _feed_cache.clear()
            _feed_cache[kunci] = (now + 15 * 60, out)
    return out


# ------------------------------------------------------------------ server
class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "EllUbillStream/1.0"

    def log_message(self, fmt, *args):
        pass  # diamkan log

    # ------------------------------------------------------------ util
    def _base(self):
        proto = (
            self.headers.get("X-Forwarded-Proto")
            or ("https" if self.headers.get("X-Forwarded-Ssl") == "on" else "http")
        ).split(",")[0].strip()
        host = self.headers.get("Host", "")
        return f"{proto}://{host}"

    def _send_json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _authorized(self):
        if not TOKEN:
            return True
        return hmac.compare_digest(self.headers.get("X-Ell-Token", ""), TOKEN)

    # ------------------------------------------------------------ router
    def do_GET(self):
        self._handle()

    def do_HEAD(self):
        self._handle()

    def _handle(self):
        u = urlparse(self.path)
        path = u.path

        if path in ("/", "/health"):
            return self._send_json(200, {"ok": True, "service": "ell-ubill-stream"})

        if path == "/api/resolve":
            if not self._authorized():
                return self._send_json(401, {"error": "token salah"})
            qs = parse_qs(u.query)
            vid = (qs.get("videoId") or [""])[0]
            if not VIDEO_ID_RE.match(vid):
                return self._send_json(400, {"error": "videoId tidak valid"})
            height = None
            try:
                h = int((qs.get("height") or ["0"])[0])
                height = h if h > 0 else None
            except ValueError:
                height = None
            try:
                info, video, audio, muxed, heights = resolve(vid, height)
            except Exception as e:  # yt-dlp gagal mendownload info
                return self._send_json(502, {"error": f"extractor gagal: {e}"})
            if not video and not muxed:
                return self._send_json(502, {"error": "tidak ada stream untuk video ini"})
            base = self._base()
            picked = video or muxed
            out = {
                "title": info.get("title") or "",
                "duration": info.get("duration") or 0,
                "qualities": heights,
                "height": (picked.get("height") or 0) if picked else 0,
                "videoUrl": f"{base}/media/{make_token(video['url'])}/video" if video else "",
                "audioUrl": f"{base}/media/{make_token(audio['url'])}/audio" if audio else "",
                "muxedUrl": f"{base}/media/{make_token(muxed['url'])}/muxed" if muxed else "",
            }
            return self._send_json(200, out)

        if path == "/api/feed":
            if not self._authorized():
                return self._send_json(401, {"error": "token salah"})
            qs = parse_qs(u.query)
            q = (qs.get("q") or [""])[0][:80].strip()
            cat = (qs.get("cat") or ["featured"])[0][:20].strip()
            try:
                videos = fetch_feed(q or None, cat)
            except Exception as e:  # yt-dlp gagal total
                return self._send_json(502, {"error": f"feed gagal: {e}"})
            if not videos:
                return self._send_json(502, {"error": "feed kosong dari sumber"})
            return self._send_json(200, {"ok": True, "videos": videos})

        if path.startswith("/media/"):
            parts = path.strip("/").split("/")
            if len(parts) != 3:
                return self._send_json(404, {"error": "jalur tidak dikenal"})
            target = parse_token(parts[1])
            if not target:
                return self._send_json(403, {"error": "token media tidak valid/kedaluwarsa"})
            return self._proxy(target)

        return self._send_json(404, {"error": "tidak ditemukan"})

    def _proxy(self, target):
        """Salurkan byte stream dari YouTube ke HP, teruskan header Range."""
        p = urlparse(target)
        if p.scheme not in ("http", "https") or not p.hostname:
            return self._send_json(502, {"error": "url target tidak valid"})
        rel = p.path or "/"
        if p.query:
            rel += "?" + p.query
        cls = HTTPSConnection if p.scheme == "https" else HTTPConnection
        port = p.port or (443 if p.scheme == "https" else 80)
        conn = cls(p.hostname, port, timeout=30)
        headers = {"User-Agent": UA, "Referer": "https://www.youtube.com/"}
        rng = self.headers.get("Range")
        if rng:
            headers["Range"] = rng
        try:
            conn.request("HEAD" if self.command == "HEAD" else "GET", rel, headers=headers)
            resp = conn.getresponse()
        except Exception as e:
            try:
                conn.close()
            except Exception:
                pass
            return self._send_json(502, {"error": f"upstream gagal: {e}"})

        self.send_response(resp.status)
        for h in ("Content-Type", "Content-Length", "Content-Range",
                  "Accept-Ranges", "ETag", "Last-Modified"):
            v = resp.getheader(h)
            if v:
                self.send_header(h, v)
        self.end_headers()
        if self.command == "HEAD":
            conn.close()
            return
        try:
            while True:
                chunk = resp.read(65536)
                if not chunk:
                    break
                self.wfile.write(chunk)
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            conn.close()


def main():
    srv = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    print(f"ell-ubill-stream mendengarkan di port {PORT}", flush=True)
    if not TOKEN:
        print("PERINGATAN: ELL_TOKEN kosong — server terbuka untuk siapa saja!", flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()
