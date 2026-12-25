import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

// ------------------------------------------------------------------ Warna
// Tema gelap sama seperti Tab Nonton: permukaan #0A0A0A, kartu #1C1C22,
// aksen rose. Wishlist dibuat khusus buat nyimpen video kiriman pacar
// (TikTok / IG / YouTube dll) lengkap thumbnail, peta, kategori, dan
// galeri foto kenangan di tiap tempat.

const _bg = Color(0xFF0A0A0A);
const _kartu = Color(0xFF1C1C22);
const _kartu2 = Color(0xFF262626);
const _garis = Color(0xFF27272F);
const _t2 = Color(0xFFA1A1AA);
const _rose = Color(0xFFFF4D8D);
const _amber = Color(0xFFFF9F43);
const _cyan = Color(0xFF38BDF8);
const _hijau = Color(0xFF2ECC71);
const _ungu = Color(0xFFAA5FFA);
const _abu = Color(0xFFF6F6F6); // dipakai halaman lain lewat gambar()

// ------------------------------------------------------------------ Bagikan ke aplikasi
/// Teks/link yang dibagikan dari TikTok/IG/browser ke Ell & Ubill
/// (intent ACTION_SEND dari Android, lewat MethodChannel 'ellubill/share').
final ValueNotifier<String?> shareMasuk = ValueNotifier<String?>(null);
const _kanalShare = MethodChannel('ellubill/share');
bool _shareTerpasang = false;

/// Pasang penerima share sekali saja (dipanggil dari Home di main.dart).
/// Sekalian cek share yang datang pas aplikasi baru dibuka dari keadaan mati.
void pasangShareMasuk() {
  if (_shareTerpasang) return;
  _shareTerpasang = true;
  _kanalShare.setMethodCallHandler((call) async {
    if (call.method == 'shareMasuk') {
      final teks = (call.arguments ?? '').toString();
      if (teks.isNotEmpty) shareMasuk.value = teks;
    }
  });
  _kanalShare.invokeMethod<String>('ambil').then((v) {
    if (v != null && v.isNotEmpty) shareMasuk.value = v;
  }).catchError((_) => null);
}

// ------------------------------------------------------------------ Foto lokal
// Dipakai juga oleh bagikan.dart & momen.dart — jangan dihapus namanya.

Future<String> _salinFoto(XFile x) async {
  final dir = await getApplicationDocumentsDirectory();
  final tujuan = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
  await File(x.path).copy(tujuan);
  return tujuan;
}

Future<String?> ambilFoto() async {
  final x = await ImagePicker()
      .pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 75);
  if (x == null) return null;
  return _salinFoto(x);
}

Future<List<String>> ambilBanyakFoto(ImageSource sumber) async {
  final picker = ImagePicker();
  final hasil = <String>[];
  if (sumber == ImageSource.camera) {
    final x = await picker.pickImage(
        source: ImageSource.camera, maxWidth: 1080, imageQuality: 75);
    if (x != null) hasil.add(await _salinFoto(x));
  } else {
    final xs = await picker.pickMultiImage(maxWidth: 1080, imageQuality: 75);
    for (final x in xs) {
      hasil.add(await _salinFoto(x));
    }
  }
  return hasil;
}

Widget gambar(String? path) => path != null && File(path).existsSync()
    ? Image.file(File(path),
        fit: BoxFit.cover, width: double.infinity, height: double.infinity)
    : Container(
        color: _abu,
        width: double.infinity,
        height: double.infinity,
        child: const Icon(Icons.add_photo_alternate_outlined,
            size: 32, color: Color(0xFF999999)));

// ------------------------------------------------------------------ Kategori

class _Kat {
  final String nama;
  final IconData ikon;
  final Color warna;
  const _Kat(this.nama, this.ikon, this.warna);
}

const _semuaKat = <_Kat>[
  _Kat('Kuliner', Icons.restaurant_rounded, Color(0xFFFF9F43)),
  _Kat('Cafe Estetik', Icons.local_cafe_rounded, Color(0xFFC98A5B)),
  _Kat('Pantai', Icons.beach_access_rounded, Color(0xFF38BDF8)),
  _Kat('Gunung & Alam', Icons.landscape_rounded, Color(0xFF2ECC71)),
  _Kat('Kota & Jalan-jalan', Icons.location_city_rounded, Color(0xFFAA5FFA)),
  _Kat('Taman', Icons.park_rounded, Color(0xFF7ED957)),
  _Kat('Museum & Budaya', Icons.museum_rounded, Color(0xFFE8C872)),
  _Kat('Belanja', Icons.shopping_bag_rounded, Color(0xFFFF4D8D)),
  _Kat('Hiburan', Icons.movie_rounded, Color(0xFFFF6B6B)),
  _Kat('Staycation', Icons.hotel_rounded, Color(0xFF6BC5FF)),
  _Kat('Lainnya', Icons.favorite_rounded, Color(0xFFFF4D8D)),
];

_Kat _katDari(dynamic nama) => _semuaKat.firstWhere(
      (k) => k.nama == (nama ?? '').toString(),
      orElse: () => _semuaKat.last,
    );

// ------------------------------------------------------------------ Platform

class _Plat {
  final String nama;
  final IconData ikon;
  final Color warna;
  const _Plat(this.nama, this.ikon, this.warna);
}

const _platTikTok = _Plat('TikTok', Icons.music_note_rounded, Color(0xFF25F4EE));
const _platIg =
    _Plat('Instagram', Icons.camera_alt_rounded, Color(0xFFFF4D8D));
const _platYt = _Plat('YouTube', Icons.play_circle_rounded, Color(0xFFFF3B30));
const _platMaps = _Plat('Google Maps', Icons.place_rounded, Color(0xFF2ECC71));
const _platWeb = _Plat('Web', Icons.language_rounded, Color(0xFFA1A1AA));

_Plat _platDariLink(String link) {
  final u = Uri.tryParse(link.toLowerCase());
  final h = u?.host ?? '';
  if (h.contains('tiktok')) return _platTikTok;
  if (h.contains('instagram') || h.contains('instagr.am')) return _platIg;
  if (h.contains('youtube') || h.contains('youtu.be')) return _platYt;
  if (h.contains('google.') && (h.contains('maps') || link.toLowerCase().contains('maps'))) {
    return _platMaps;
  }
  if (h.contains('maps.app') || h.contains('goo.gl')) return _platMaps;
  return _platWeb;
}

_Plat _platDariNama(String nama) => switch (nama) {
      'TikTok' => _platTikTok,
      'Instagram' => _platIg,
      'YouTube' => _platYt,
      'Google Maps' => _platMaps,
      _ => _platWeb,
    };

_Plat _platWishlist(Map<String, dynamic> w) {
  final tersimpan = (w['plat'] ?? '').toString();
  if (tersimpan.isNotEmpty && tersimpan != 'Web') return _platDariNama(tersimpan);
  return _platDariLink((w['link'] ?? '').toString());
}

// ------------------------------------------------------------------ Util teks

String _bersihLink(String teks) {
  final m = RegExp(r'https?://\S+').firstMatch(teks);
  if (m == null) return teks.trim();
  return m.group(0)!.replaceAll(RegExp(r'[)\].,;]+$'), '');
}

int _angka(Object? v, [int awal = 0]) => v is num ? v.toInt() : awal;

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _tglIndo(String iso) {
  final t = DateTime.tryParse(iso);
  if (t == null) return '';
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

void _snack(BuildContext c, String pesan) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(pesan),
      backgroundColor: _kartu2,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _garis)),
    ));
}

Future<void> _bukaUrl(BuildContext c, String? mentah, String pesanKosong) async {
  final url = _bersihLink((mentah ?? '').toString());
  var berhasil = false;
  if (url.startsWith('http')) {
    try {
      berhasil = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
  if (!berhasil && c.mounted) _snack(c, pesanKosong);
}

// ------------------------------------------------------- Ambil meta dari link
// Thumbnail TikTok/IG/YouTube diambil otomatis dari link-nya:
// - YouTube: gambar i.ytimg.com dari ID video (+ judul lewat noembed)
// - TikTok: endpoint oEmbed resmi (thumbnail_url + title)
// - Instagram & web lain: og:image dari halaman embed / halaman aslinya
// Kalau gagal semua, pengguna bisa pilih screenshot dari galeri manual.

Future<String?> _ambilTeks(Uri url, {bool ramah = true}) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(url).timeout(const Duration(seconds: 10));
    req.headers.set('User-Agent',
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36');
    req.headers.set('Accept-Language', 'id-ID,id;q=0.9,en;q=0.8');
    final resp = await req.close().timeout(const Duration(seconds: 12));
    final teks = await resp.transform(utf8.decoder).join();
    return teks;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<Map<String, dynamic>?> _ambilJson(Uri url) async {
  final teks = await _ambilTeks(url);
  if (teks == null) return null;
  try {
    final v = jsonDecode(teks);
    return v is Map ? Map<String, dynamic>.from(v) : null;
  } catch (_) {
    return null;
  }
}

String? _og(String html, String properti) {
  final pola = [
    RegExp('property="$properti"[^>]*content="([^"]+)"'),
    RegExp('content="([^"]+)"[^>]*property="$properti"'),
    RegExp("property='$properti'[^>]*content='([^']+)'"),
  ];
  for (final p in pola) {
    final m = p.firstMatch(html);
    if (m != null) {
      return m
          .group(1)!
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'");
    }
  }
  return null;
}

String? _idYoutube(String link) {
  final u = Uri.tryParse(link);
  if (u == null) return null;
  if (u.host.contains('youtu.be') && u.pathSegments.isNotEmpty) {
    return u.pathSegments.first;
  }
  if (!u.host.contains('youtube.com')) return null;
  if (u.queryParameters['v'] != null) return u.queryParameters['v'];
  if (u.pathSegments.length > 1) return u.pathSegments[1];
  return null;
}

Future<({String? thumb, String? judul})> _metaDariLink(String linkMentah) async {
  final link = _bersihLink(linkMentah);
  final u = Uri.tryParse(link);
  if (u == null || !link.startsWith('http')) {
    return (thumb: null, judul: null);
  }
  final plat = _platDariLink(link);
  try {
    if (plat.nama == 'YouTube') {
      final id = _idYoutube(link);
      String? judul;
      final j = await _ambilJson(Uri.https('noembed.com', '/embed', {'url': link}));
      if (j != null) {
        judul = (j['title'] ?? '').toString();
        final t = (j['thumbnail_url'] ?? '').toString();
        if (t.isNotEmpty) return (thumb: t, judul: judul.isEmpty ? null : judul);
      }
      if (id != null) {
        return (thumb: 'https://i.ytimg.com/vi/$id/hqdefault.jpg', judul: judul);
      }
      return (thumb: null, judul: null);
    }
    if (plat.nama == 'TikTok') {
      final j = await _ambilJson(
          Uri.https('www.tiktok.com', '/oembed', {'url': link}));
      if (j != null) {
        final t = (j['thumbnail_url'] ?? '').toString();
        final judul = (j['title'] ?? '').toString();
        if (t.isNotEmpty) {
          return (thumb: t, judul: judul.isEmpty ? null : judul);
        }
      }
      // Lanjut ke og:image halaman aslinya.
      final html = await _ambilTeks(u);
      if (html != null) {
        return (thumb: _og(html, 'og:image'), judul: _og(html, 'og:title'));
      }
      return (thumb: null, judul: null);
    }
    if (plat.nama == 'Instagram') {
      final seg = u.pathSegments;
      final i = seg.indexWhere((s) => s == 'p' || s == 'reel' || s == 'tv');
      if (i >= 0 && i + 1 < seg.length) {
        final kode = seg[i + 1];
        final html = await _ambilTeks(Uri.https(
            'www.instagram.com', '/p/$kode/embed/captioned/'));
        if (html != null) {
          final t = _og(html, 'og:image');
          if (t != null) return (thumb: t, judul: _og(html, 'og:title'));
        }
      }
      final html = await _ambilTeks(u);
      if (html != null) {
        return (thumb: _og(html, 'og:image'), judul: _og(html, 'og:title'));
      }
      return (thumb: null, judul: null);
    }
    if (plat.nama != 'Google Maps') {
      final html = await _ambilTeks(u);
      if (html != null) {
        return (thumb: _og(html, 'og:image'), judul: _og(html, 'og:title'));
      }
    }
  } catch (_) {}
  return (thumb: null, judul: null);
}

// ------------------------------------------------------- Koordinat dari teks

({double lat, double lng})? _koordinatDariTeks(String teks) {
  final pola = <RegExp>[
    RegExp(r'@(-?\d{1,3}\.\d+),(-?\d{1,3}\.\d+)'),
    RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)'),
    RegExp(r'[?&](?:query|q|ll)=(-?\d+\.\d+)(?:%2C|,)(-?\d+\.\d+)'),
    RegExp(r'^\s*(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)\s*$'),
  ];
  for (final p in pola) {
    final m = p.firstMatch(teks);
    if (m != null) {
      final lat = double.tryParse(m.group(1)!);
      final lng = double.tryParse(m.group(2)!);
      if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
        return (lat: lat, lng: lng);
      }
    }
  }
  return null;
}

/// Link pendek Google Maps (maps.app.goo.gl) tidak membawa koordinat,
/// jadi diikuti redirect-nya lalu dicari koordinat di URL tujuan.
Future<({double lat, double lng})?> _koordinatDariRedirect(String linkMentah) async {
  final link = _bersihLink(linkMentah);
  final u = Uri.tryParse(link);
  if (u == null) return null;
  final client = HttpClient();
  try {
    final req = await client.getUrl(u).timeout(const Duration(seconds: 10));
    req.headers.set('User-Agent', 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36');
    final resp = await req.close().timeout(const Duration(seconds: 12));
    try {
      await resp.drain<void>();
    } catch (_) {}
    for (final r in resp.redirects.reversed) {
      final titik = _koordinatDariTeks(r.location.toString());
      if (titik != null) return titik;
    }
    final efisien = resp.isRedirect ? '${resp.headers.value('location') ?? ''}' : '';
    if (efisien.isNotEmpty) return _koordinatDariTeks(efisien);
  } catch (_) {}
  finally {
    client.close(force: true);
  }
  return null;
}

String _urlMapsUntuk(Map<String, dynamic> w,
    {double? lat, double? lng}) {
  final link = _bersihLink((w['maps'] ?? '').toString());
  if (link.startsWith('http')) return link;
  final la = lat ?? (w['lat'] is num ? (w['lat'] as num).toDouble() : null);
  final lo = lng ?? (w['lng'] is num ? (w['lng'] as num).toDouble() : null);
  final tempat = (w['tempat'] ?? '').toString().trim();
  if (la != null && lo != null) {
    return 'https://www.google.com/maps/search/?api=1&query=$la,$lo';
  }
  if (tempat.isNotEmpty) {
    return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(tempat)}';
  }
  return '';
}

// ------------------------------------------------------------------ JSON lama

List<Map<String, dynamic>> _bacaDaftar(String? raw) {
  if (raw == null || raw.isEmpty) return [];
  try {
    final v = jsonDecode(raw);
    if (v is! List) return [];
    return v.whereType<Map>().map((e) {
      final m = Map<String, dynamic>.from(e);
      m.putIfAbsent('kat', () => 'Lainnya');
      m.putIfAbsent('m', () => <String>[]);
      return m;
    }).toList();
  } catch (_) {
    return [];
  }
}

List<String> _momenDari(Map<String, dynamic> w) => w['m'] is List
    ? List<String>.from((w['m'] as List).whereType<String>())
    : <String>[];

double? _latW(Map<String, dynamic> w) => w['lat'] is num ? (w['lat'] as num).toDouble() : null;
double? _lngW(Map<String, dynamic> w) => w['lng'] is num ? (w['lng'] as num).toDouble() : null;

// ------------------------------------------------------------------ Widget kecil

Widget _bintangBaris(int nilai, {double ukuran = 16, Function(int)? pilih}) {
  final panggil = pilih;
  return Row(mainAxisSize: MainAxisSize.min, children: [
    for (var i = 1; i <= 5; i++)
      GestureDetector(
        onTap: panggil == null ? null : () => panggil(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Icon(
            i <= nilai ? Icons.star_rounded : Icons.star_border_rounded,
            size: ukuran,
            color: i <= nilai ? _amber : const Color(0xFF4A4A55),
          ),
        ),
      ),
  ]);
}

Widget _lencana(IconData ikon, String teks, Color warna) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC000000),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ikon, size: 13, color: warna),
        const SizedBox(width: 5),
        Text(teks,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    );

/// Sampul kartu: foto cover lokal > thumbnail dari link > gradien kategori.
Widget _sampul(Map<String, dynamic> w) {
  final g = (w['g'] ?? '').toString();
  if (g.isNotEmpty && File(g).existsSync()) {
    return Image.file(File(g),
        fit: BoxFit.cover, width: double.infinity, height: double.infinity);
  }
  final thumb = (w['thumb'] ?? '').toString();
  final katnya = _katDari(w['kat']);
  Widget cadangan() => Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              katnya.warna.withAlpha(120),
              _kartu2,
            ],
          ),
        ),
        child: Center(
          child: Icon(katnya.ikon, size: 54, color: Colors.white.withAlpha(210)),
        ),
      );
  if (thumb.startsWith('http')) {
    return Image.network(
      thumb,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (c, e, s) => cadangan(),
      loadingBuilder: (c, anak, p) =>
          p == null ? anak : const Center(child: CircularProgressIndicator(color: _rose, strokeWidth: 2)),
    );
  }
  return cadangan();
}

InputDecoration _dekorasi(String label, String hint, {Widget? suffix, IconData? ikon}) =>
    InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _t2, fontSize: 13),
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF6E6E78), fontSize: 13),
      filled: true,
      fillColor: _kartu,
      prefixIcon: ikon == null ? null : Icon(ikon, color: _t2, size: 20),
      suffixIcon: suffix,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _garis)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _garis)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _rose)),
    );

Widget _labelSeksi(String teks) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(teks.toUpperCase(),
          style: const TextStyle(
              color: _t2,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4)),
    );

// ================================================================== HALAMAN UTAMA

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});
  @override
  State<WishlistPage> createState() => _WishlistState();
}

class _WishlistState extends State<WishlistPage> {
  List<Map<String, dynamic>> wish = [];
  SharedPreferences? prefs;
  String status = 'Semua'; // Semua | Mau | Sudah | Favorit
  String kat = 'Semua';
  String cari = '';
  int urut = 0; // 0 Terbaru, 1 Rating, 2 Nama
  static const _labelUrut = ['Terbaru', 'Rating tertinggi', 'Nama A–Z'];

  @override
  void initState() {
    super.initState();
    muat();
    shareMasuk.addListener(_dengarShare);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dengarShare();
    });
  }

  @override
  void dispose() {
    shareMasuk.removeListener(_dengarShare);
    super.dispose();
  }

  void _dengarShare() {
    final teks = shareMasuk.value;
    if (teks == null || teks.isEmpty) return;
    shareMasuk.value = null;
    _dariShare(teks);
  }

  /// Link yang dibagikan dari TikTok/IG: langsung bukakan form yang
  /// link (dan judul saran dari caption) sudah terisi.
  Future<void> _dariShare(String teksMentah) async {
    final link = _bersihLink(teksMentah);
    if (!link.startsWith('http')) {
      if (mounted) _snack(context, 'Itu bukan link. Bagikan link videonya ya');
      return;
    }
    var saranJudul = '';
    for (final baris in teksMentah.split('\n')) {
      final b = baris.trim();
      if (b.isNotEmpty && !b.contains('http')) {
        saranJudul = b;
        break;
      }
    }
    if (saranJudul.length > 90) saranJudul = saranJudul.substring(0, 90);
    final hasil = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                _FormWishlist(linkAwal: link, judulAwal: saranJudul)));
    if (hasil == null || !mounted) return;
    setState(() => wish.add(hasil));
    simpan();
    _snack(context, 'Wishlist tersimpan ♥');
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = p;
      wish = _bacaDaftar(p.getString('wish'));
    });
  }

  void simpan() => prefs?.setString('wish', jsonEncode(wish));

  int _jumlahStatus(String s) => switch (s) {
        'Mau' => wish.where((w) => w['ok'] != true).length,
        'Sudah' => wish.where((w) => w['ok'] == true).length,
        'Favorit' => wish.where((w) => w['fav'] == true).length,
        _ => wish.length,
      };

  bool _cocokStatus(Map<String, dynamic> w) => switch (status) {
        'Mau' => w['ok'] != true,
        'Sudah' => w['ok'] == true,
        'Favorit' => w['fav'] == true,
        _ => true,
      };

  List<Map<String, dynamic>> get _tampil {
    final q = cari.trim().toLowerCase();
    final hasil = wish.where((w) {
      if (!_cocokStatus(w)) return false;
      if (kat != 'Semua' && _katDari(w['kat']).nama != kat) return false;
      if (q.isEmpty) return true;
      final gabung =
          '${w['t']} ${w['tempat']} ${w['alamat']} ${w['c']} ${_platWishlist(w).nama}'
              .toLowerCase();
      return gabung.contains(q);
    }).toList();
    if (urut == 0) {
      return hasil.reversed.toList();
    } else if (urut == 1) {
      hasil.sort((a, b) => _angka(b['r']).compareTo(_angka(a['r'])));
    } else {
      hasil.sort((a, b) =>
          (a['t'] ?? '').toString().compareTo((b['t'] ?? '').toString()));
    }
    return hasil;
  }

  Future<void> buka(Map<String, dynamic> w) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => _DetailWishlist(
                w: w,
                simpan: simpan,
                hapus: () {
                  wish.remove(w);
                  simpan();
                })));
    if (mounted) setState(() {});
  }

  Future<void> tambah() async {
    final hasil = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => const _FormWishlist()));
    if (hasil == null || !mounted) return;
    setState(() => wish.add(hasil));
    simpan();
    _snack(context, 'Wishlist tersimpan. Tinggal buka pas mau jalan ♥');
  }

  void acak([Map<String, dynamic>? kecuali]) {
    var sisa = wish.where((w) => w['ok'] != true).toList();
    if (sisa.isEmpty) sisa = List.of(wish);
    if (sisa.isEmpty) {
      _snack(context, 'Belum ada wishlist. Tambah dulu ya ♥');
      return;
    }
    if (kecuali != null && sisa.length > 1) {
      sisa = sisa.where((w) => !identical(w, kecuali)).toList();
    }
    final w = sisa[Random().nextInt(sisa.length)];
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _kartu,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Ke sini yuk!',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(height: 150, width: double.infinity, child: _sampul(w)),
          ),
          const SizedBox(height: 12),
          Text((w['t'] ?? '').toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          if ((w['tempat'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text((w['tempat'] ?? '').toString(),
                style: const TextStyle(color: _t2, fontSize: 13)),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () {
                Navigator.pop(c);
                acak(w);
              },
              child: const Text('Acak Lagi', style: TextStyle(color: _t2))),
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Tutup', style: TextStyle(color: _t2))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _rose),
              onPressed: () {
                Navigator.pop(c);
                buka(w);
              },
              child: const Text('Lihat Tempatnya')),
        ],
      ),
    );
  }

  Future<void> aksiCepat(Map<String, dynamic> w) async {
    final sudah = w['ok'] == true;
    final fav = w['fav'] == true;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _kartu,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(_platWishlist(w).ikon, color: _platWishlist(w).warna),
            title: Text('Buka video ${_platWishlist(w).nama}',
                style: const TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(c);
              _bukaUrl(context, (w['link'] ?? '').toString(),
                  'Belum ada link video. Isi dulu di halaman detail ya');
            },
          ),
          ListTile(
            leading: const Icon(Icons.place_rounded, color: _hijau),
            title: const Text('Buka di Google Maps',
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(c);
              _bukaUrl(context, _urlMapsUntuk(w),
                  'Belum ada titik peta. Pilih titiknya di halaman detail dulu ya');
            },
          ),
          ListTile(
            leading: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: _rose),
            title: Text(fav ? 'Hapus dari Favorit' : 'Jadikan Favorit',
                style: const TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(c);
              setState(() => w['fav'] = !fav);
              simpan();
            },
          ),
          ListTile(
            leading: Icon(sudah ? Icons.refresh_rounded : Icons.check_circle_rounded,
                color: sudah ? _amber : _hijau),
            title: Text(sudah ? 'Tandai Belum ke Sana' : 'Tandai Sudah ke Sana',
                style: const TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(c);
              setState(() {
                w['ok'] = !sudah;
                w['tglSudah'] = !sudah ? DateTime.now().toIso8601String() : '';
              });
              simpan();
              _snack(context, !sudah ? 'Asyik, sudah ke sana ♥' : 'Dikembalikan ke daftar mau');
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF5449)),
            title: const Text('Hapus Wishlist',
                style: TextStyle(color: Color(0xFFFF5449))),
            onTap: () async {
              Navigator.pop(c);
              final ya = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  backgroundColor: _kartu,
                  title: const Text('Hapus wishlist ini?',
                      style: TextStyle(color: Colors.white)),
                  content: Text((w['t'] ?? '').toString(),
                      style: const TextStyle(color: _t2)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: const Text('Batal', style: TextStyle(color: _t2))),
                    FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5449)),
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Hapus')),
                  ],
                ),
              );
              if (ya == true && mounted) {
                setState(() => wish.remove(w));
                simpan();
              }
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget kartu(Map<String, dynamic> w) {
    final katnya = _katDari(w['kat']);
    final plat = _platWishlist(w);
    final sudah = w['ok'] == true;
    final judul = (w['t'] ?? '').toString();
    final tempat = (w['tempat'] ?? '').toString();
    return Container(
      decoration: BoxDecoration(
        color: _kartu,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _garis),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => buka(w),
        onLongPress: () => aksiCepat(w),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              _sampul(w),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x73000000)],
                    stops: [0.55, 1],
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: _lencana(plat.ikon, plat.nama, plat.warna),
              ),
              if (w['fav'] == true)
                const Positioned(
                  top: 10,
                  right: 10,
                  child: Icon(Icons.favorite_rounded, color: _rose, size: 20),
                ),
              if ((w['link'] ?? '').toString().isNotEmpty)
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                        color: Color(0xCC000000), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 20),
                  ),
                ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: sudah ? _hijau : const Color(0xCC000000),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(sudah ? 'Sudah ke sini' : 'Mau ke sini',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(katnya.ikon, size: 13, color: katnya.warna),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(katnya.nama.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: katnya.warna,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8)),
                ),
              ]),
              const SizedBox(height: 5),
              Text(judul.isEmpty ? 'Tanpa judul' : judul,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.25)),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.place_outlined, size: 13, color: _t2),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(tempat.isEmpty ? 'Tempat belum diisi' : tempat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _t2, fontSize: 12)),
                ),
              ]),
              const SizedBox(height: 6),
              _angka(w['r']) > 0
                  ? _bintangBaris(_angka(w['r']), ukuran: 14)
                  : const Text('Belum dinilai',
                      style: TextStyle(color: Color(0xFF6E6E78), fontSize: 11)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _segmen(String label, int jumlah) {
    final aktif = status == label;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => status = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: aktif ? _rose : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('$label · $jumlah',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: aktif ? Colors.white : _t2,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  Widget _chipKategori(String nama, IconData ikon, Color warna) {
    final aktif = kat == nama;
    return GestureDetector(
      onTap: () => setState(() => kat = nama),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: aktif ? warna : _kartu,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: aktif ? warna : _garis),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ikon, size: 15, color: aktif ? Colors.white : warna),
          const SizedBox(width: 6),
          Text(nama,
              style: TextStyle(
                  color: aktif ? Colors.white : Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _kosong() => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _rose.withAlpha(28),
                border: Border.all(color: _rose.withAlpha(80)),
              ),
              child: const Icon(Icons.favorite_border_rounded, size: 42, color: _rose),
            ),
            const SizedBox(height: 18),
            const Text('Belum ada wishlist',
                style: TextStyle(
                    color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
                'Tempel link TikTok atau IG kiriman sayang kamu di sini.\nThumbnail dan petanya kami rapihkan otomatis.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _t2, fontSize: 13, height: 1.5)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: tambah,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah dari Video'),
              style: FilledButton.styleFrom(
                  backgroundColor: _rose,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30))),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tampil = _tampil;
    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: tambah,
        backgroundColor: _rose,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Wishlist',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.paddingOf(context).top + 14, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: _rose.withAlpha(26),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: _rose.withAlpha(110)),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.favorite_rounded, size: 13, color: _rose),
                  SizedBox(width: 6),
                  Text('WISHLIST BERDUA',
                      style: TextStyle(
                          color: _rose,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3)),
                ]),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => urut = (urut + 1) % 3),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _kartu,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _garis),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.swap_vert_rounded, size: 15, color: _t2),
                    const SizedBox(width: 5),
                    Text(_labelUrut[urut],
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => acak(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _kartu,
                    shape: BoxShape.circle,
                    border: Border.all(color: _garis),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded,
                      size: 17, color: _amber),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Tempat Impian Kita',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3)),
            const SizedBox(height: 5),
            const Text(
                'Video kiriman sayang, tersimpan rapih di sini —\ntinggal buka, langsung gas jalan.',
                style: TextStyle(color: _t2, fontSize: 13, height: 1.45)),
            const SizedBox(height: 14),
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _kartu,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _garis),
              ),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: _t2, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Cari judul, tempat, atau catatan...',
                      hintStyle: TextStyle(color: Color(0xFF6E6E78), fontSize: 13.5),
                    ),
                    onChanged: (v) => setState(() => cari = v),
                  ),
                ),
                if (cari.isNotEmpty)
                  GestureDetector(
                    onTap: () => setState(() => cari = ''),
                    child: const Icon(Icons.close_rounded, color: _t2, size: 18),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _kartu,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _garis),
              ),
              child: Row(children: [
                _segmen('Semua', _jumlahStatus('Semua')),
                _segmen('Mau', _jumlahStatus('Mau')),
                _segmen('Sudah', _jumlahStatus('Sudah')),
                _segmen('Favorit', _jumlahStatus('Favorit')),
              ]),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _chipKategori('Semua', Icons.grid_view_rounded, _rose),
                  for (final k in _semuaKat) _chipKategori(k.nama, k.ikon, k.warna),
                ],
              ),
            ),
          ]),
        ),
        Expanded(
          child: wish.isEmpty
              ? _kosong()
              : tampil.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.search_off_rounded, size: 44, color: _t2),
                          const SizedBox(height: 12),
                          const Text('Tidak ada yang cocok',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          const Text(
                              'Coba ubah kata pencarian atau kategori/layarnya ya.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _t2, fontSize: 13)),
                        ]),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.60,
                      ),
                      itemCount: tampil.length,
                      itemBuilder: (c, i) => kartu(tampil[i]),
                    ),
        ),
      ]),
    );
  }
}

// ================================================================== FORM TAMBAH / UBAH

class _FormWishlist extends StatefulWidget {
  final Map<String, dynamic>? lama;

  /// Diisi saat datang dari tombol Bagikan TikTok/IG — form langsung
  /// terisi link-nya dan thumbnail diambil otomatis.
  final String linkAwal;
  final String judulAwal;
  const _FormWishlist({this.lama, this.linkAwal = '', this.judulAwal = ''});
  @override
  State<_FormWishlist> createState() => _FormState();
}

class _FormState extends State<_FormWishlist> {
  final linkC = TextEditingController();
  final judulC = TextEditingController();
  final tempatC = TextEditingController();
  final alamatC = TextEditingController();
  final mapsC = TextEditingController();
  final catatanC = TextEditingController();
  final budgetC = TextEditingController();

  String kat = 'Lainnya';
  bool fav = false;
  bool mengambil = false;
  String platNama = 'Web';
  String thumbUrl = '';
  String? coverLokal;
  double? lat;
  double? lng;

  @override
  void initState() {
    super.initState();
    final w = widget.lama;
    if (w != null) {
      linkC.text = (w['link'] ?? '').toString();
      judulC.text = (w['t'] ?? '').toString();
      tempatC.text = (w['tempat'] ?? '').toString();
      alamatC.text = (w['alamat'] ?? '').toString();
      mapsC.text = (w['maps'] ?? '').toString();
      catatanC.text = (w['c'] ?? '').toString();
      budgetC.text = (w['budget'] ?? '').toString();
      kat = _katDari(w['kat']).nama;
      fav = w['fav'] == true;
      platNama = _platWishlist(w).nama;
      thumbUrl = (w['thumb'] ?? '').toString();
      coverLokal = (w['g'] ?? '').toString().isEmpty ? null : (w['g'] ?? '').toString();
      lat = _latW(w);
      lng = _lngW(w);
    } else if (widget.linkAwal.isNotEmpty) {
      linkC.text = widget.linkAwal;
      judulC.text = widget.judulAwal;
      platNama = _platDariLink(widget.linkAwal).nama;
      final idYt = _idYoutube(widget.linkAwal);
      if (idYt != null) {
        thumbUrl = 'https://i.ytimg.com/vi/$idYt/hqdefault.jpg';
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ambilOtomatis();
      });
    }
  }

  @override
  void dispose() {
    for (final c in [linkC, judulC, tempatC, alamatC, mapsC, catatanC, budgetC]) {
      c.dispose();
    }
    super.dispose();
  }

  void _linkBerubah(String v) {
    final link = _bersihLink(v);
    final plat = _platDariLink(link);
    setState(() => platNama = plat.nama);
    if (plat.nama == 'YouTube') {
      final id = _idYoutube(link);
      if (id != null && coverLokal == null) {
        setState(() => thumbUrl = 'https://i.ytimg.com/vi/$id/hqdefault.jpg');
      }
    }
  }

  Future<void> _tempelClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final teks = data?.text?.trim() ?? '';
    if (teks.isEmpty) {
      if (mounted) _snack(context, 'Papan klip kosong');
      return;
    }
    linkC.text = _bersihLink(teks);
    _linkBerubah(linkC.text);
    if (mounted) _snack(context, 'Link ditempel. Tekan "Ambil Thumbnail"');
  }

  Future<void> _ambilOtomatis() async {
    final link = _bersihLink(linkC.text);
    if (!link.startsWith('http')) {
      _snack(context, 'Tempel link TikTok / IG / YouTube dulu ya');
      return;
    }
    setState(() => mengambil = true);
    final hasil = await _metaDariLink(link);
    if (!mounted) return;
    setState(() {
      mengambil = false;
      platNama = _platDariLink(link).nama;
      if ((hasil.thumb ?? '').isNotEmpty) thumbUrl = hasil.thumb!;
      if (judulC.text.trim().isEmpty && (hasil.judul ?? '').isNotEmpty) {
        judulC.text = hasil.judul!;
      }
    });
    _snack(context,
        hasil.thumb != null ? 'Thumbnail berhasil diambil ♥' : 'Otomatis gagal — pilih cover dari galeri ya');
  }

  Future<void> _pilihCover() async {
    final f = await ambilFoto();
    if (f != null && mounted) setState(() => coverLokal = f);
  }

  Future<void> _pilihPeta() async {
    final awal = (lat != null && lng != null)
        ? LatLng(lat!, lng!)
        : const LatLng(-6.9175, 107.6191); // Bandung
    final hasil = await Navigator.push<({double lat, double lng, String alamat})>(
      context,
      MaterialPageRoute(
          builder: (_) => _PemilihTitik(awal: awal, alamatAwal: alamatC.text)),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      lat = hasil.lat;
      lng = hasil.lng;
      if (hasil.alamat.isNotEmpty) alamatC.text = hasil.alamat;
    });
    _snack(context, 'Titik peta tersimpan');
  }

  Future<void> _deteksiKoordinat() async {
    var titik = _koordinatDariTeks(mapsC.text);
    titik ??= _koordinatDariTeks(linkC.text);
    titik ??= await _koordinatDariRedirect(mapsC.text);
    if (!mounted) return;
    if (titik == null) {
      _snack(context, 'Koordinat tidak ketemu dari link. Pilih manual di peta ya');
      return;
    }
    setState(() {
      lat = titik!.lat;
      lng = titik.lng;
    });
    _snack(context, 'Koordinat ketemu dari link ♥');
  }

  Future<void> _simpan() async {
    final judul = judulC.text.trim();
    if (judul.isEmpty) {
      _snack(context, 'Isi judulnya dulu ya');
      return;
    }
    final link = _bersihLink(linkC.text);
    // Coba cari koordinat dari link maps kalau belum dipilih manual.
    if (lat == null) {
      var titik = _koordinatDariTeks(mapsC.text);
      titik ??= await _koordinatDariRedirect(mapsC.text);
      if (titik != null && mounted) {
        lat = titik.lat;
        lng = titik.lng;
      }
    }
    if (!mounted) return;
    final baru = <String, dynamic>{...?widget.lama};
    baru.addAll({
      't': judul,
      'link': link,
      'maps': _bersihLink(mapsC.text),
      'kat': kat,
      'tempat': tempatC.text.trim(),
      'alamat': alamatC.text.trim(),
      'c': catatanC.text.trim(),
      'budget': budgetC.text.trim(),
      'fav': fav,
      'plat': _platDariLink(link).nama,
      'thumb': thumbUrl,
    });
    if (coverLokal != null) baru['g'] = coverLokal;
    if (lat != null && lng != null) {
      baru['lat'] = lat;
      baru['lng'] = lng;
    } else {
      baru.remove('lat');
      baru.remove('lng');
    }
    baru.putIfAbsent('ok', () => false);
    baru.putIfAbsent('r', () => 0);
    baru.putIfAbsent('m', () => <String>[]);
    Navigator.pop(context, baru);
  }

  Widget _pratinjauCover() {
    final dummy = <String, dynamic>{
      'g': coverLokal ?? '',
      'thumb': thumbUrl,
      'kat': kat,
    };
    return GestureDetector(
      onTap: _pilihCover,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 190,
          width: double.infinity,
          decoration: BoxDecoration(
            color: _kartu,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _garis),
          ),
          child: Stack(fit: StackFit.expand, children: [
            _sampul(dummy),
            Positioned(
              left: 12,
              bottom: 12,
              child: _LencanaCover(_platDariNama(platNama)),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xCC000000),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.photo_library_outlined, size: 13, color: Colors.white),
                  SizedBox(width: 5),
                  Text('Ganti cover',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.lama != null;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(edit ? 'Ubah Wishlist' : 'Tambah Wishlist',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [
          IconButton(
            tooltip: 'Favorit',
            icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: fav ? _rose : _t2),
            onPressed: () => setState(() => fav = !fav),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, MediaQuery.paddingOf(context).top + 4, 16, 110),
        children: [
          if (widget.linkAwal.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: _hijau.withAlpha(22),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _hijau.withAlpha(110)),
              ),
              child: const Row(children: [
                Icon(Icons.share_rounded, size: 17, color: _hijau),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                      'Dibagikan ke Ell & Ubill ♥ Thumbnail lagi diambil otomatis dari link-nya.',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4)),
                ),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          _labelSeksi('Link Video — Dari Pacar'),
          TextField(
            controller: linkC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Link TikTok / IG / YouTube / dll',
                'Tempel link videonya di sini...',
                ikon: Icons.link_rounded,
                suffix: IconButton(
                  icon: const Icon(Icons.content_paste_rounded, color: _rose),
                  tooltip: 'Tempel dari papan klip',
                  onPressed: _tempelClipboard,
                )),
            onChanged: _linkBerubah,
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: mengambil ? null : _ambilOtomatis,
                icon: mengambil
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _rose))
                    : const Icon(Icons.auto_awesome_rounded, size: 17),
                label: Text(mengambil ? 'Mengambil...' : 'Ambil Thumbnail Otomatis'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _rose,
                  side: const BorderSide(color: _rose),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pilihCover,
                icon: const Icon(Icons.photo_library_outlined, size: 17),
                label: const Text('Cover dari Galeri'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: _garis),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          const Text(
              'Thumbnail TikTok/IG/YouTube kami ambil otomatis dari link-nya. Kalau gagal, pilih screenshot videonya dari galeri.',
              style: TextStyle(color: _t2, fontSize: 12, height: 1.45)),
          const SizedBox(height: 14),
          _pratinjauCover(),
          _labelSeksi('Judul & Tempat'),
          TextField(
            controller: judulC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Judul', 'cth: Cafe di atas bukit viral di TikTok',
                ikon: Icons.title_rounded),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: tempatC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Nama tempat', 'cth: Kopi Senja Dago',
                ikon: Icons.place_outlined),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: alamatC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Alamat / patokan', 'cth: Jl. Dago no. 12, Bandung',
                ikon: Icons.location_on_outlined),
          ),
          _labelSeksi('Kategori'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in _semuaKat)
              GestureDetector(
                onTap: () => setState(() => kat = k.nama),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    color: kat == k.nama ? k.warna : _kartu,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                        color: kat == k.nama ? k.warna : _garis),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(k.ikon,
                        size: 15,
                        color: kat == k.nama ? Colors.white : k.warna),
                    const SizedBox(width: 6),
                    Text(k.nama,
                        style: TextStyle(
                            color: kat == k.nama ? Colors.white : Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
          ]),
          _labelSeksi('Peta Lokasi'),
          TextField(
            controller: mapsC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Link Google Maps', 'Tempel link maps-nya di sini...',
                ikon: Icons.map_outlined),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pilihPeta,
                icon: const Icon(Icons.my_location_rounded, size: 17),
                label: const Text('Pilih Titik di Peta'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hijau,
                  side: const BorderSide(color: _hijau),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _deteksiKoordinat,
                icon: const Icon(Icons.link_rounded, size: 17),
                label: const Text('Deteksi dari Link'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: _garis),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ]),
          if (lat != null && lng != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.check_circle_rounded, size: 16, color: _hijau),
              const SizedBox(width: 6),
              Text('Titik tersimpan: ${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}',
                  style: const TextStyle(color: _hijau, fontSize: 12.5)),
            ]),
          ],
          _labelSeksi('Lainnya'),
          TextField(
            controller: budgetC,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Estimasi budget (opsional)',
                'cth: ± Rp150rb/orang',
                ikon: Icons.payments_outlined),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: catatanC,
            minLines: 3,
            maxLines: 5,
            style: const TextStyle(color: Colors.white),
            decoration: _dekorasi('Catatan berdua',
                'Kenapa pengen ke sini? Yang dikirim dia pas kapan?',
                ikon: Icons.sticky_note_2_outlined),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _simpan,
            icon: const Icon(Icons.favorite_rounded, size: 18),
            label: Text(edit ? 'Simpan Perubahan' : 'Simpan Wishlist',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            style: FilledButton.styleFrom(
              backgroundColor: _rose,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lencana platform di pratinjau cover form (ikon mengikuti link yang ditempel).
class _LencanaCover extends StatelessWidget {
  final _Plat plat;
  const _LencanaCover(this.plat);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(plat.ikon, size: 13, color: plat.warna),
        const SizedBox(width: 5),
        Text(plat.nama,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

// ================================================================== PEMILIH TITIK PETA

const _gayaPetaGelap = '''
[
  {"elementType":"geometry","stylers":[{"color":"#1b1b22"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#a1a1aa"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#1b1b22"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#2e2e3a"}]},
  {"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#c9c9d1"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#141229"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#23232e"}]},
  {"featureType":"transit","elementType":"geometry","stylers":[{"color":"#23232e"}]}
]
''';

class _PemilihTitik extends StatefulWidget {
  final LatLng awal;
  final String alamatAwal;
  const _PemilihTitik({required this.awal, this.alamatAwal = ''});
  @override
  State<_PemilihTitik> createState() => _PemilihState();
}

class _PemilihState extends State<_PemilihTitik> {
  GoogleMapController? map;
  late LatLng titik = widget.awal;
  late String alamat = widget.alamatAwal;
  int urutan = 0;

  Future<void> diam() async {
    final n = ++urutan;
    final t = titik;
    if (mounted) setState(() => alamat = 'Mencari alamat...');
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted || n != urutan) return;
    var hasil = '';
    try {
      final j = await _ambilJson(Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '${t.latitude}',
        'lon': '${t.longitude}',
        'accept-language': 'id',
      }));
      hasil = (j?['display_name'] ?? '').toString();
    } catch (_) {}
    if (mounted && n == urutan) setState(() => alamat = hasil);
  }

  Future<void> cari(String q) async {
    if (q.trim().isEmpty) return;
    try {
      final teks = await _ambilTeks(Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'limit': '1',
        'q': q.trim(),
        'accept-language': 'id',
      }));
      if (!mounted || teks == null) return;
      final v = jsonDecode(teks);
      if (v is! List || v.isEmpty) {
        _snack(context, 'Tempat tidak ditemukan');
        return;
      }
      final t = LatLng(double.parse(v[0]['lat'].toString()),
          double.parse(v[0]['lon'].toString()));
      map?.animateCamera(CameraUpdate.newLatLngZoom(t, 17));
    } catch (_) {
      if (mounted) _snack(context, 'Belum bisa mencari, cek internet');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Pilih Titik di Peta',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(target: widget.awal, zoom: 16),
              style: _gayaPetaGelap,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              onMapCreated: (c) => map = c,
              onCameraMoveStarted: () => urutan++,
              onCameraMove: (k) => titik = k.target,
              onCameraIdle: diam,
            ),
            const IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 48),
                  child: Icon(Icons.location_on_rounded, size: 48, color: _rose),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xCC000000),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: _amber),
                  SizedBox(width: 6),
                  Text('Geser peta sampai pin tepat di tempatnya',
                      style: TextStyle(color: Colors.white, fontSize: 12)),
                ]),
              ),
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              TextField(
                textInputAction: TextInputAction.search,
                onSubmitted: cari,
                style: const TextStyle(color: Colors.white),
                decoration: _dekorasi('Cari tempat atau alamat',
                    'cth: Kopi Senja Dago, Bandung',
                    ikon: Icons.search_rounded),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text(
                    alamat.isEmpty ? 'Geser peta untuk memilih titik' : alamat,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _t2, fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _rose),
                  icon: const Icon(Icons.check_rounded, color: Colors.white),
                  label: const Text('Pakai Titik Ini'),
                  onPressed: () => Navigator.pop<({double lat, double lng, String alamat})>(
                      context, (
                    lat: titik.latitude,
                    lng: titik.longitude,
                    alamat: alamat == 'Mencari alamat...' ? '' : alamat,
                  )),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ================================================================== DETAIL

class _DetailWishlist extends StatefulWidget {
  final Map<String, dynamic> w;
  final VoidCallback simpan;
  final VoidCallback hapus;
  const _DetailWishlist(
      {required this.w, required this.simpan, required this.hapus});
  @override
  State<_DetailWishlist> createState() => _DetailState();
}

class _DetailState extends State<_DetailWishlist> {
  Map<String, dynamic> get w => widget.w;

  void ubah(VoidCallback f) {
    setState(f);
    widget.simpan();
  }

  void _bukaVideo() => _bukaUrl(context, (w['link'] ?? '').toString(),
      'Belum ada link video. Buka Ubah Wishlist untuk mengisinya ya');

  void _bukaMaps() => _bukaUrl(context, _urlMapsUntuk(w),
      'Belum ada titik peta. Pilih titiknya lewat tombol "Ubah Titik" ya');

  Future<void> _pilihTitik() async {
    final awal = (_latW(w) != null && _lngW(w) != null)
        ? LatLng(_latW(w)!, _lngW(w)!)
        : const LatLng(-6.9175, 107.6191);
    final hasil = await Navigator.push<({double lat, double lng, String alamat})>(
      context,
      MaterialPageRoute(
          builder: (_) =>
              _PemilihTitik(awal: awal, alamatAwal: (w['alamat'] ?? '').toString())),
    );
    if (hasil == null || !mounted) return;
    ubah(() {
      w['lat'] = hasil.lat;
      w['lng'] = hasil.lng;
      if (hasil.alamat.isNotEmpty) w['alamat'] = hasil.alamat;
    });
    _snack(context, 'Titik peta diperbarui ♥');
  }

  Future<void> _ubah() async {
    final hasil = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => _FormWishlist(lama: w)));
    if (hasil == null || !mounted) return;
    ubah(() {
      w.clear();
      w.addAll(hasil);
    });
    _snack(context, 'Wishlist diperbarui');
  }

  Future<void> _editCatatan() async {
    final c = TextEditingController(text: (w['c'] ?? '').toString());
    final hasil = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: _kartu,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Catatan Berdua',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: c,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          style: const TextStyle(color: Colors.white),
          decoration: _dekorasi('Catatan', 'Tulis kenapa pengen ke sini...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('Batal', style: TextStyle(color: _t2))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _rose),
              onPressed: () => Navigator.pop(d, c.text.trim()),
              child: const Text('Simpan')),
        ],
      ),
    );
    c.dispose();
    if (hasil != null && mounted) ubah(() => w['c'] = hasil);
  }

  Future<void> _tambahKenangan() async {
    final sumber = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: _kartu,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: _rose),
            title: const Text('Pilih dari Galeri',
                style: TextStyle(color: Colors.white)),
            subtitle: const Text('Bisa banyak foto sekaligus',
                style: TextStyle(color: _t2, fontSize: 12)),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_rounded, color: _cyan),
            title: const Text('Ambil Foto Baru',
                style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (sumber == null || !mounted) return;
    final foto = await ambilBanyakFoto(sumber);
    if (foto.isEmpty || !mounted) return;
    ubah(() => w['m'] = [..._momenDari(w), ...foto]);
    _snack(context, '${foto.length} foto kenangan ditambahkan ♥');
  }

  Future<void> _lihatFoto(String path) async {
    await showDialog<String?>(
      context: context,
      builder: (d) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(children: [
          InteractiveViewer(
            child: Image.file(File(path), fit: BoxFit.contain),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                style: IconButton.styleFrom(backgroundColor: const Color(0x99000000)),
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF5449)),
                onPressed: () => Navigator.pop(d, 'hapus'),
              ),
              const SizedBox(width: 8),
              IconButton(
                style: IconButton.styleFrom(backgroundColor: const Color(0x99000000)),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(d),
              ),
            ]),
          ),
        ]),
      ),
    ).then((nilai) async {
      if (nilai == 'hapus' && mounted) {
        final ya = await showDialog<bool>(
          context: context,
          builder: (d2) => AlertDialog(
            backgroundColor: _kartu,
            title: const Text('Hapus foto kenangan ini?',
                style: TextStyle(color: Colors.white)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d2, false),
                  child: const Text('Batal', style: TextStyle(color: _t2))),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5449)),
                  onPressed: () => Navigator.pop(d2, true),
                  child: const Text('Hapus')),
            ],
          ),
        );
        if (ya == true && mounted) {
          ubah(() => w['m'] = _momenDari(w).where((f) => f != path).toList());
        }
      }
    });
  }

  Future<void> _tanyaHapus() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: _kartu,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus wishlist ini?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text((w['t'] ?? '').toString(),
            style: const TextStyle(color: _t2)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Batal', style: TextStyle(color: _t2))),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5449)),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    widget.hapus();
    Navigator.pop(context);
  }

  Widget _bulat(IconData ikon, Color warna, VoidCallback aksi) => GestureDetector(
        onTap: aksi,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xCC000000),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Icon(ikon, size: 19, color: warna),
        ),
      );

  Widget _kartuSeksi({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _kartu,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _garis),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final katnya = _katDari(w['kat']);
    final plat = _platWishlist(w);
    final sudah = w['ok'] == true;
    final momen = _momenDari(w);
    final lat = _latW(w);
    final lng = _lngW(w);
    final tempat = (w['tempat'] ?? '').toString();
    final alamat = (w['alamat'] ?? '').toString();
    final catatan = (w['c'] ?? '').toString();
    final budget = (w['budget'] ?? '').toString();
    final tglSudah = _tglIndo((w['tglSudah'] ?? '').toString());

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.paddingOf(context).top + 64, 16, 44),
          children: [
            // ------------------------------------------------ Hero video
            GestureDetector(
              onTap: _bukaVideo,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: AspectRatio(
                  aspectRatio: 4 / 5,
                  child: Stack(fit: StackFit.expand, children: [
                    _sampul(w),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x40000000),
                            Color(0x00000000),
                            Color(0xB3000000),
                          ],
                          stops: [0, 0.45, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      left: 14,
                      child: _lencana(plat.ikon, plat.nama, plat.warna),
                    ),
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(235),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withAlpha(90),
                                blurRadius: 18,
                                offset: const Offset(0, 6)),
                          ],
                        ),
                        child: const Icon(Icons.play_arrow_rounded,
                            size: 38, color: Color(0xFF111111)),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: katnya.warna.withAlpha(230),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(katnya.ikon, size: 13, color: Colors.white),
                            const SizedBox(width: 5),
                            Text(katnya.nama,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800)),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(sudah ? 'Sudah ke sini' : 'Mau ke sini',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text((w['t'] ?? '').toString().isEmpty ? 'Tanpa judul' : (w['t'] ?? '').toString(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.25)),
            if (tempat.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.place_rounded, size: 17, color: _rose),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tempat,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
            ],
            if (alamat.isNotEmpty) ...[
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.only(left: 23),
                child: Text(alamat,
                    style: const TextStyle(color: _t2, fontSize: 13, height: 1.4)),
              ),
            ],
            const SizedBox(height: 14),
            // ------------------------------------------------ Tombol aksi
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _bukaVideo,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Buka ${plat.nama}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  style: FilledButton.styleFrom(
                    backgroundColor: _rose,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _bukaMaps,
                  icon: const Icon(Icons.place_outlined),
                  label: const Text('Buka Maps',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: _garis),
                    backgroundColor: _kartu,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            // ------------------------------------------------ Peta
            Row(children: [
              const Text('Lokasi di Peta',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              const Spacer(),
              TextButton.icon(
                onPressed: _pilihTitik,
                icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                label: Text(lat != null ? 'Ubah Titik' : 'Pilih Titik',
                    style: const TextStyle(color: _rose, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _bukaMaps,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 195,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _kartu,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _garis),
                  ),
                  child: lat != null && lng != null
                      ? Stack(fit: StackFit.expand, children: [
                          AbsorbPointer(
                            child: GoogleMap(
                              initialCameraPosition: CameraPosition(
                                  target: LatLng(lat, lng), zoom: 16),
                              style: _gayaPetaGelap,
                              zoomControlsEnabled: false,
                              mapToolbarEnabled: false,
                              myLocationButtonEnabled: false,
                              markers: {
                                Marker(
                                  markerId: const MarkerId('w'),
                                  position: LatLng(lat, lng),
                                  infoWindow: InfoWindow(
                                      title: tempat.isEmpty
                                          ? 'Di sini ♥'
                                          : tempat),
                                ),
                              },
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xCC000000),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.open_in_new_rounded,
                                    size: 13, color: _hijau),
                                const SizedBox(width: 5),
                                const Text('Ketuk untuk buka Google Maps',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700)),
                              ]),
                            ),
                          ),
                        ])
                      : const Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.map_outlined, size: 38, color: _t2),
                            SizedBox(height: 8),
                            Text('Belum ada titik peta',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700)),
                            SizedBox(height: 3),
                            Text('Ketuk "Pilih Titik" buat tandai tempatnya',
                                style: TextStyle(color: _t2, fontSize: 12)),
                          ]),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // ------------------------------------------------ Meta
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chipMeta(katnya.ikon, katnya.nama, katnya.warna),
              _chipMeta(plat.ikon, plat.nama, plat.warna),
              if (budget.isNotEmpty)
                _chipMeta(Icons.payments_outlined, budget, _amber),
              if (sudah && tglSudah.isNotEmpty)
                _chipMeta(Icons.event_available_rounded, 'Ke sana: $tglSudah', _hijau),
            ]),
            const SizedBox(height: 16),
            // ------------------------------------------------ Rating
            _kartuSeksi(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Rating tempat ini',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Ketuk bintang buat nilai bareng-bareng',
                    style: TextStyle(color: _t2, fontSize: 12)),
                const SizedBox(height: 10),
                _bintangBaris(_angka(w['r']),
                    ukuran: 34, pilih: (n) => ubah(() => w['r'] = n)),
              ]),
            ),
            const SizedBox(height: 12),
            // ------------------------------------------------ Catatan
            _kartuSeksi(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('Catatan Berdua',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                  const Spacer(),
                  GestureDetector(
                    onTap: _editCatatan,
                    child: const Icon(Icons.edit_rounded, size: 17, color: _rose),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  catatan.isEmpty
                      ? 'Belum ada catatan. Ketuk pensil buat nulis kenapa pengen ke sini.'
                      : catatan,
                  style: TextStyle(
                      color: catatan.isEmpty ? _t2 : Colors.white70,
                      fontSize: 13.5,
                      height: 1.5),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            // ------------------------------------------------ Galeri kenangan
            Row(children: [
              const Text('Foto Kenangan',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: _rose.withAlpha(26),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _rose.withAlpha(90)),
                ),
                child: Text('${momen.length} foto',
                    style: const TextStyle(
                        color: _rose, fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 4),
            const Text('Foto-foto momen kalian di tempat ini. Ketuk foto buat lihat besar.',
                style: TextStyle(color: _t2, fontSize: 12.5)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final f in momen)
                  GestureDetector(
                    onTap: () => _lihatFoto(f),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: gambar(f),
                    ),
                  ),
                GestureDetector(
                  onTap: _tambahKenangan,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _kartu,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _garis),
                    ),
                    child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, size: 26, color: _rose),
                          SizedBox(height: 5),
                          Text('Tambah',
                              style: TextStyle(
                                  color: _t2,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                        ]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // ------------------------------------------------ Status sudah/mau
            if (!sudah)
              FilledButton.icon(
                onPressed: () {
                  ubah(() {
                    w['ok'] = true;
                    w['tglSudah'] = DateTime.now().toIso8601String();
                  });
                  _snack(context, 'Asyik! Sudah ke sana ♥ Jangan lupa foto kenangannya');
                },
                icon: const Icon(Icons.favorite_rounded, size: 18),
                label: const Text('Tandai Sudah ke Sana',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                style: FilledButton.styleFrom(
                  backgroundColor: _rose,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _hijau.withAlpha(22),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _hijau.withAlpha(110)),
                ),
                child: Row(children: [
                  const Icon(Icons.check_circle_rounded, color: _hijau, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tglSudah.isEmpty
                          ? 'Sudah pernah ke sini ♥'
                          : 'Sudah ke sini · $tglSudah ♥',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ubah(() {
                      w['ok'] = false;
                      w['tglSudah'] = '';
                    }),
                    child: const Text('Batalkan', style: TextStyle(color: _t2)),
                  ),
                ]),
              ),
          ],
        ),
        // ------------------------------------------------ Kepala melayang
        Positioned(
          top: MediaQuery.paddingOf(context).top + 10,
          left: 16,
          right: 16,
          child: Row(children: [
            _bulat(Icons.arrow_back_rounded, Colors.white,
                () => Navigator.pop(context)),
            const Spacer(),
            _bulat(
              w['fav'] == true
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              w['fav'] == true ? _rose : Colors.white,
              () => ubah(() => w['fav'] = w['fav'] != true),
            ),
            const SizedBox(width: 8),
            _bulat(Icons.edit_rounded, Colors.white, _ubah),
            const SizedBox(width: 8),
            _bulat(Icons.delete_outline_rounded, const Color(0xFFFF5449),
                _tanyaHapus),
          ]),
        ),
      ]),
    );
  }

  Widget _chipMeta(IconData ikon, String teks, Color warna) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: warna.withAlpha(24),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: warna.withAlpha(110)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: 5),
          Text(teks,
              style: TextStyle(
                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );
}
