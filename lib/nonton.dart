import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter, FontFeature;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController, AndroidWebViewCookieManager;
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' hide Video;
import 'tampilan_rave.dart';

const _uaStreamYt =
    'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip';

/// Token bawaan server stream (harus sama dengan ELL_TOKEN di server).
const _serverTokenBawaan = 'ellubill-stream';
const _serverUrlBawaan =
    'https://ell-ubill-production.up.railway.app';
const _surface = Color(0xFF0A0A0A);
const _surfaceDim = Color(0xFF121212);
const _containerLow = Color(0xFF141229);
const _container = Color(0xFF1C1C22);
const _containerHigh = Color(0xFF262626);
const _surfaceBright = Color(0xFF32323C);
const _outlineVar = Color(0xFF27272F);
const _outline = Color(0xFF3A3A44);
const _variant = Color(0xFFA1A1AA);
const _online = Color(0xFF2ECC71);
const _danger = Color(0xFFFF5449);
const _rose = Color(0xFFFF4D8D);
const _amber = Color(0xFFFF9F43);
const _cyan = Color(0xFF38BDF8);
const _kaca = Color(0xB81C1C22);
const _panel = Color(0xF21C1C22);

const _kEll = [Color(0xFFFF4D8D), Color(0xFFFF9F43)];
const _kUbill = [Color(0xFF38BDF8), Color(0xFFAA5FFA)];

TextStyle _gaya(double ukuran, FontWeight tebal, [Color warna = Colors.white]) =>
    TextStyle(
        color: warna, fontSize: ukuran, fontWeight: tebal, height: 1.3);

ShapeBorder _bentuk(double r) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(r),
      side: const BorderSide(color: _outlineVar),
    );

InputDecoration _dekor(String label) => InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _variant),
      enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: _outlineVar)),
      focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.white)),
    );

String _huruf(String nama) {
  final t = nama.trim();
  if (t.isEmpty) return '?';
  return String.fromCharCode(t.runes.first).toUpperCase();
}

// ------------------------------------------------------------------ Model

/// Satu video yang dipilih berdua. Dipakai untuk riwayat Firestore,
/// contoh video di Pemilih Platform, dan yang disukai.
/// Kontrol pemutar ditempel di atas video (true, seperti acuan) atau di
/// bar bawah video (false) — cadangan bila kebijakan toko berubah.
const bool _kontrolDiAtasVideo = true;

class _Video {
  final String id;
  final String judul;
  final String platform;
  final String link;
  final String thumb;
  final String durasi;

  /// Detik mulai tontonan (dari banner gabung / posisi terakhir riwayat).
  final double posisiAwal;

  const _Video({
    this.id = '',
    required this.judul,
    this.platform = 'Web',
    this.link = '',
    this.thumb = '',
    this.durasi = '',
    this.posisiAwal = 0,
  });

  Map<String, dynamic> keJson() => {
        'id': id,
        'judul': judul,
        'platform': platform,
        'link': link,
        'thumb': thumb,
        'durasi': durasi,
        'posisiAwal': posisiAwal,
      };

  factory _Video.dariJson(Map<String, dynamic> j) => _Video(
        id: (j['id'] ?? '').toString(),
        judul: (j['judul'] ?? '').toString(),
        platform: (j['platform'] ?? 'Web').toString(),
        link: (j['link'] ?? '').toString(),
        thumb: (j['thumb'] ?? '').toString(),
        durasi: (j['durasi'] ?? '').toString(),
        posisiAwal: (j['posisiAwal'] as num?)?.toDouble() ?? 0,
      );

  _Video salin(
          {String? id,
          String? thumb,
          String? judul,
          String? link,
          double? posisiAwal}) =>
      _Video(
        id: id ?? this.id,
        judul: judul ?? this.judul,
        platform: platform,
        link: link ?? this.link,
        thumb: thumb ?? this.thumb,
        durasi: durasi,
        posisiAwal: posisiAwal ?? this.posisiAwal,
      );
}

String? _idYoutubeDariUri(Uri u) {
  if (u.host.contains('youtu.be') && u.pathSegments.isNotEmpty) {
    return u.pathSegments.first;
  }
  if (!u.host.contains('youtube.com')) return null;
  if (u.queryParameters['v'] != null) return u.queryParameters['v'];
  if (u.pathSegments.length > 1) return u.pathSegments[1];
  return null;
}


/// videoId YouTube yang ketat dari link: hanya /watch?v=, /shorts/, /live/,
/// /embed/, /v/ dan youtu.be — halaman lain (beranda, feed) bukan video.
String? _videoIdYtDariLink(String link) {
  final u = Uri.tryParse(link);
  if (u == null) return null;
  final host = u.host.toLowerCase();
  if (host.contains('youtu.be')) {
    return u.pathSegments.isNotEmpty ? u.pathSegments.first : null;
  }
  if (!host.contains('youtube.com')) return null;
  final v = u.queryParameters['v'];
  if (v != null && v.isNotEmpty) return v;
  if (u.pathSegments.length >= 2 &&
      const {'shorts', 'live', 'embed', 'v'}.contains(u.pathSegments[0])) {
    return u.pathSegments[1];
  }
  return null;
}

/// ID tontonan Netflix dari URL /watch/<id>.
String? _idNetfDariLink(String link) {
  final u = Uri.tryParse(link);
  if (u == null) return null;
  if (!u.host.toLowerCase().contains('netflix')) return null;
  final seg = u.pathSegments;
  for (var i = 0; i + 1 < seg.length; i++) {
    if (seg[i] == 'watch' && seg[i + 1].isNotEmpty) return seg[i + 1];
  }
  return null;
}

/// Catat video YouTube ke riwayat berdua tanpa duplikat: Firestore dicek
/// per link (update yang lama), RTDB watch_history memakai videoId
/// sebagai kunci sehingga tontonan yang sama hanya satu catatan.
Future<void> _catatRiwayatMedia(_Video v) async {
  try {
    await _simpanKeRiwayat(v.link, v.judul);
    if (Firebase.apps.isNotEmpty && v.id.isNotEmpty) {
      final p = await _muatPasangan();
      await FirebaseDatabase.instance
          .ref('watch_history/${_roomIdDari(p.a, p.p)}/${v.id}')
          .set({
        'platform': v.platform,
        'videoUrl': v.link,
        'title': v.judul,
        'thumb': v.thumb.isNotEmpty ? v.thumb : _thumbUntuk(v.link, ''),
        'videoId': v.id,
        'mediaId': v.id,
        'timestamp': ServerValue.timestamp,
        'lastPosition': v.posisiAwal,
      });
    }
  } catch (_) {}
}

Future<void> _catatRiwayatYt(_Video v) => _catatRiwayatMedia(v);

/// Tulis status ruang aktif langsung saat video diketuk di penjelajahan,
/// supaya banner gabung muncul di HP pasangan seketika.
Future<void> _tulisStatusAwalMedia(_Video v, String platId) async {
  try {
    if (Firebase.apps.isEmpty) return;
    final p = await _muatPasangan();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    await FirebaseDatabase.instance
        .ref('watch_rooms/${_roomIdDari(p.a, p.p)}')
        .update({
      'platform': platId,
      'videoId': v.id,
      'mediaId': v.id,
      'videoUrl': v.link,
      'title': v.judul,
      'isPlaying': true,
      'isBuffering': false,
      'positionSeconds': v.posisiAwal,
      'playbackRate': 1,
      'active': true,
      'updatedBy': uid,
      'updatedAt': ServerValue.timestamp,
    });
  } catch (_) {}
}

Future<void> _tulisStatusAwalYt(_Video v) =>
    _tulisStatusAwalMedia(v, 'youtube');

String _sumberDariUri(Uri u) {
  final h = u.host.toLowerCase();
  if (h.contains('youtu')) return 'YouTube';
  if (h.contains('netflix')) return 'Netflix';
  if (h.contains('primevideo')) return 'Prime';
  if (h.contains('disney') || h.contains('hotstar')) return 'Disney+';
  return 'Web';
}

String _thumbUntuk(String link, String thumb) {
  if (thumb.isNotEmpty) return thumb;
  final id = _idYoutubeDariUri(Uri.tryParse(link) ?? Uri());
  return id == null ? '' : 'https://img.youtube.com/vi/$id/hqdefault.jpg';
}

/// Kunci stabil untuk daftar Disukai: link kalau ada, kalau tidak judulnya.
String _kunciVideo(_Video v) =>
    v.link.isNotEmpty ? v.link : (v.id.isNotEmpty ? v.id : v.judul);

int _detikDariDurasi(String s) {
  var total = 0;
  for (final bagian in s.trim().split(':')) {
    final n = int.tryParse(bagian.trim()) ?? 0;
    total = total * 60 + n;
  }
  return total;
}

String _formatDetik(int detik) {
  final d = detik < 0 ? 0 : detik;
  final h = d ~/ 3600;
  final m = (d % 3600) ~/ 60;
  final s = d % 60;
  String dua(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${dua(m)}:${dua(s)}' : '$m:${dua(s)}';
}

const _bulanSingkat = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _formatTanggalLengkap(DateTime d) =>
    '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}';

/// Nama & foto berdua, dibaca dari data yang sama dengan tab Profil.
Future<({String a, String p, String fotoA, String fotoP})> _muatPasangan() async {
  var a = 'Ell';
  var p = 'Ubill';
  var fotoA = '';
  var fotoP = '';
  try {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString('profil') ?? '{}');
    if (data is Map) {
      final na = (data['a_nama'] ?? '').toString().trim();
      final np = (data['p_nama'] ?? '').toString().trim();
      if (na.isNotEmpty) a = na;
      if (np.isNotEmpty) p = np;
      fotoA = (data['a_foto'] ?? '').toString();
      fotoP = (data['p_foto'] ?? '').toString();
    }
  } catch (_) {}
  return (a: a, p: p, fotoA: fotoA, fotoP: fotoP);
}

Map<String, dynamic> _setelanDefault() => {
      'autoTranslate': false,
      'restrictInvite': true,
      'hideLocation': false,
      'privateCoupleOnly': true,
      'hideAdult': true,
      'backgroundTheme': 'Ray',
      'weatherEffect': true,
      'language': 'Bahasa perangkat (Indonesia)',
      'hapticFeedback': true,
      'floatingPlayer': true,
      'muteOtherAudio': false,
      'skipSponsor': true,
    };

Map<String, dynamic> _bacaSetelan(SharedPreferences prefs) {
  final hasil = _setelanDefault();
  try {
    final data = jsonDecode(prefs.getString('ntn_setelan') ?? '{}');
    if (data is Map) {
      hasil.addAll(Map<String, dynamic>.from(data));
    }
  } catch (_) {}
  return hasil;
}

Future<void> _tulisSetelan(Map<String, dynamic> setelan) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('ntn_setelan', jsonEncode(setelan));
}

List<_Video> _bacaDisukai(SharedPreferences prefs) {
  try {
    final v = jsonDecode(prefs.getString('ntn_disukai') ?? '[]');
    if (v is! List) return [];
    return v
        .whereType<Map>()
        .map((e) => _Video.dariJson(Map<String, dynamic>.from(e)))
        .toList();
  } catch (_) {
    return [];
  }
}

Future<void> _tulisDisukai(List<_Video> daftar) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
      'ntn_disukai', jsonEncode(daftar.map((e) => e.keJson()).toList()));
}

void _toastDi(BuildContext context, String teks) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(teks)));
}

Future<void> _bukaDiBrowser(BuildContext context, String url) async {
  try {
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) _toastDi(context, 'Link tidak bisa dibuka');
  } catch (_) {
    if (context.mounted) _toastDi(context, 'Link tidak bisa dibuka');
  }
}

/// Simpan satu tontonan ke riwayat Firestore bersama. Mengembalikan pesan
/// kesalahan, atau null kalau berhasil.
Future<String?> _simpanKeRiwayat(String link, String judul,
    {double? posisi}) async {
  if (Firebase.apps.isEmpty) return 'Firebase belum tersambung';
  var teks = link.trim();
  if (!teks.startsWith('http')) teks = 'https://$teks';
  final u = Uri.tryParse(teks);
  if (u == null || !u.host.contains('.')) return 'Link belum benar';
  try {
    final col = FirebaseFirestore.instance.collection('riwayat');
    final data = <String, dynamic>{
      'judul': judul.trim().isEmpty ? u.host : judul.trim(),
      'link': teks,
      'waktu': Timestamp.now(),
      if (posisi != null) 'posisi': posisi,
    };
    // Anti-duplikat: link yang sama memperbarui catatan lama, bukan
    // membuat entri riwayat baru setiap kali video diketuk.
    final ada = await col.where('link', isEqualTo: teks).limit(1).get();
    if (ada.docs.isNotEmpty) {
      await ada.docs.first.reference.update(data);
    } else {
      await col.add(data);
    }
    return null;
  } catch (_) {
    return 'Gagal menyimpan. Cek Firestore dan Rules.';
  }
}

/// Gambar thumbnail video. Kalau tidak ada / gagal dimuat, tampil kotak
/// Russ bergambar tombol putar (tidak pernah kotak rusak).
Widget _gambarVideo(_Video v, {double ukuranIkon = 34}) {
  final thumb = _thumbUntuk(v.link, v.thumb);
  final kosong = Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2E1854), Color(0xFF121438)],
      ),
    ),
    child: Center(
        child: Icon(Icons.play_arrow_rounded,
            color: _variant, size: ukuranIkon)),
  );
  if (thumb.isEmpty) return kosong;
  return Image.network(
    thumb,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => kosong,
  );
}

/// Dialog "Status Ruang Berdua" — catatan singkat berdua.
/// Mengembalikan catatan baru kalau ditekan Simpan, null kalau batal.
Future<String?> _dialogStatusBerdua(
  BuildContext context, {
  required String namaA,
  required String namaP,
  required String fotoA,
  required String fotoP,
  required String catatanAwal,
}) async {
  final ctrl = TextEditingController(text: catatanAwal);
  final hasil = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: const Color(0xB30A0A0A),
    transitionDuration: const Duration(milliseconds: 260),
    transitionBuilder: (_, anim, __, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(anim),
          child: child),
    ),
    pageBuilder: (c, _, __) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: _panel,
          shape: _bentuk(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: Text('Status Ruang Berdua',
                        style: _gaya(17, FontWeight.w700))),
                IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close, color: _variant),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(
                  width: 66,
                  height: 40,
                  child: Stack(children: [
                    _Avatar(
                        huruf: _huruf(namaA), ukuran: 40, warna: _kEll, foto: fotoA),
                    Positioned(
                      left: 26,
                      child: _Avatar(
                          huruf: _huruf(namaP),
                          ukuran: 40,
                          warna: _kUbill,
                          foto: fotoP),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$namaA & $namaP',
                            style: _gaya(15, FontWeight.w700)),
                        Text('Terhubung Privat Berdua',
                            style: _gaya(12, FontWeight.w400, _online)),
                      ]),
                ),
              ]),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Catatan singkat berdua',
                    style: _gaya(12, FontWeight.w500, _variant)),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: ctrl,
                style: _gaya(14, FontWeight.w400),
                cursorColor: Colors.white,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _containerHigh,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _outlineVar),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _surface,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () => Navigator.pop(c, ctrl.text),
                  child: const Text('Simpan'),
                ),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
  ctrl.dispose();
  return hasil;
}

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String fotoA = '';
  String fotoP = '';
  String catatan = 'Lagi kangen nonton bareng malam ini';
  bool rayAktif = true;
  String cari = '';
  bool bukaBanner = false;
  CollectionReference<Map<String, dynamic>>? _riwayat;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _aliran;
  StreamSubscription<DatabaseEvent>? _langgananBanner;
  Map<String, dynamic>? _statusRuang;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _riwayat = FirebaseFirestore.instance.collection('riwayat');
      _aliran = _riwayat!
          .orderBy('waktu', descending: true)
          .limit(50)
          .snapshots(includeMetadataChanges: true);
    }
    _muatProfil();
  }

  @override
  void dispose() {
    _langgananBanner?.cancel();
    super.dispose();
  }

  // Nama diambil dari data yang sama dengan tab Profil
  Future<void> _muatProfil() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pasangan = await _muatPasangan();
      final setelan = _bacaSetelan(prefs);
      if (!mounted) return;
      setState(() {
        namaA = pasangan.a;
        namaP = pasangan.p;
        fotoA = pasangan.fotoA;
        fotoP = pasangan.fotoP;
        catatan =
            prefs.getString('ntn_catatan') ?? catatan;
        rayAktif = setelan['backgroundTheme'] != 'Gelap Pekat';
      });
      _pasangBanner();
    } catch (_) {}
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  String? _idYoutube(Uri u) => _idYoutubeDariUri(u);

  String _sumber(Uri u) => _sumberDariUri(u);

  /// Pasang listener status ruang nobar pasangan untuk banner gabung.
  void _pasangBanner() {
    _langgananBanner?.cancel();
    if (Firebase.apps.isEmpty) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final ref = FirebaseDatabase.instance
          .ref('watch_rooms/${_roomIdDari(namaA, namaP)}');
      _langgananBanner = ref.onValue.listen((ev) {
        if (!mounted) return;
        final v = ev.snapshot.value;
        if (v is Map) {
          final m = v.map((k, val) => MapEntry(k.toString(), val));
          final peserta = m['participants'];
          final nPeserta = peserta is Map ? peserta.length : 0;
          final sedangAktif = m['active'] == true && nPeserta > 0;
          if (!sedangAktif ||
              (uid.isNotEmpty &&
                  (m['updatedBy'] ?? '').toString() == uid)) {
            setState(() => _statusRuang = null);
          } else {
            setState(() => _statusRuang = m);
          }
        } else {
          setState(() => _statusRuang = null);
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  /// Banner "Sedang Nonton Bareng" bila pasangan sedang aktif di ruang nobar.
  Widget _bannerGabung() {
    final r = _statusRuang;
    if (r == null) return const SizedBox.shrink();
    final url = (r['videoUrl'] ?? '').toString();
    if (url.isEmpty) return const SizedBox.shrink();
    final platId = (r['platform'] ?? '').toString();
    final namaPlat = platId.isEmpty ? 'Web' : _namaDariId(platId);
    final judul = (r['title'] ?? '').toString();
    final mainBareng = r['isPlaying'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF0F0F19).withValues(alpha: 0.45),
        shape: _bentuk(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _bukaRuang(_Video(
            id: (r['videoId'] ?? 'bareng').toString(),
            judul: judul.isEmpty ? namaPlat : judul,
            platform: namaPlat,
            link: url,
            thumb: _thumbUntuk(url, ''),
            posisiAwal:
                (r['positionSeconds'] as num?)?.toDouble() ?? 0,
          )),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.play_circle_fill, color: _rose, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sedang menonton... — Ketuk untuk gabung',
                        style: _gaya(14, FontWeight.w700, _rose),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        judul.isEmpty
                            ? (mainBareng
                                ? 'Pasanganmu sedang memutar'
                                : 'Pasanganmu sedang jeda')
                            : judul,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _gaya(12, FontWeight.w400, _variant),
                      ),
                    ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: _rose),
            ]),
          ),
        ),
      ),
    );
  }

  /// Buka Ruang Nonton untuk satu video dari riwayat.
  void _bukaRuang(_Video video) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => RuangNontonPage(video: video)),
    );
  }

  Future<void> _hapus(DocumentReference ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Hapus dari riwayat?', style: _gaya(18, FontWeight.w700)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Batal', style: _gaya(14, FontWeight.w700, _variant))),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('Hapus',
                  style: _gaya(14, FontWeight.w700, const Color(0xFFFF5449)))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.delete();
    } catch (_) {
      _pesan('Gagal menghapus');
    }
  }

  /// Strip geser dari bawah: [Pengaturan | Profil]
  void _menuAvatar() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: _outlineVar),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _outline,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              _menuTombol(c, Icons.settings_outlined, 'Pengaturan', () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PengaturanNontonPage()),
                ).then((_) => _muatProfil());
              }),
              const SizedBox(width: 12),
              _menuTombol(c, Icons.person_outline_rounded, 'Profil', () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfilNontonPage()),
                ).then((_) => _muatProfil());
              }),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _menuTombol(
          BuildContext c, IconData ikon, String teks, VoidCallback aksi) =>
      Expanded(
        child: Material(
          color: _containerHigh,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.pop(c);
              aksi();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(ikon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(teks, style: _gaya(14, FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );

  /// Panel aktivitas berdua, turun dari atas seperti di desain.
  void _aktivitas() {
    Widget baris(String nama, String isi, String waktu, Color warnaWaktu,
        List<Color> warnaAvatar, String foto) =>
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _containerHigh.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            _Avatar(huruf: _huruf(nama), ukuran: 36, warna: warnaAvatar, foto: foto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$nama $isi', style: _gaya(12, FontWeight.w400)),
                    const SizedBox(height: 2),
                    Text(waktu,
                        style: _gaya(12, FontWeight.w500, warnaWaktu)),
                  ]),
            ),
          ]),
        );

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: const Color(0xA60A0A0A),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      pageBuilder: (c, _, __) => Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.paddingOf(c).top + 40, 16, 0),
          child: Material(
            color: _panel,
            shape: _bentuk(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(
                      child: Text('Aktivitas $namaA & $namaP',
                          style: _gaya(15, FontWeight.w700))),
                  IconButton(
                    onPressed: () => Navigator.pop(c),
                    icon: const Icon(Icons.close, color: _variant),
                  ),
                ]),
                const SizedBox(height: 4),
                baris(namaP, 'sedang daring & siap nonton bareng', 'Baru saja',
                    _online, _kUbill, fotoP),
                const SizedBox(height: 10),
                baris(namaA, 'siap nonton bareng malam ini', '1 jam lalu',
                    _variant, _kEll, fotoA),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Catatan singkat berdua (dialog Status Ruang Berdua).
  Future<void> _statusBerdua() async {
    final hasil = await _dialogStatusBerdua(
      context,
      namaA: namaA,
      namaP: namaP,
      fotoA: fotoA,
      fotoP: fotoP,
      catatanAwal: catatan,
    );
    if (hasil == null || !mounted) return;
    final baru =
        hasil.trim().isEmpty ? 'Lagi kangen nonton bareng malam ini' : hasil.trim();
    setState(() => catatan = baru);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_catatan', baru);
    if (mounted) _pesan('Catatan berdua disimpan');
  }

  void _globe() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
      pageBuilder: (_, __, ___) => const _GlobeOverlay(),
    );
  }

  Widget _kepala() => Row(children: [
        GestureDetector(
          child: Stack(clipBehavior: Clip.none, children: [
            _Avatar(huruf: _huruf(namaA), ukuran: 36, warna: _kEll, foto: fotoA),
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _online,
                  shape: BoxShape.circle,
                  border: Border.all(color: _surface, width: 2),
                ),
              ),
            ),
          ]),
        ),
        Expanded(
          child: Center(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(
                    text: 'ell',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        letterSpacing: -0.5)),
                const TextSpan(
                    text: '&',
                    style: TextStyle(
                        color: _rose,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic)),
                const TextSpan(
                    text: 'ubill',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        letterSpacing: -0.5)),
              ]),
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const TampilanRavePage())),
          icon: const Icon(Icons.palette_outlined,
              color: Colors.white, size: 24),
          tooltip: 'Tampilan Rave (placeholder)',
        ),
        IconButton(
          onPressed: _aktivitas,
          icon: Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.group_outlined, color: Colors.white, size: 24),
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: _rose,
                  shape: BoxShape.circle,
                  border: Border.all(color: _surface, width: 1.5),
                ),
              ),
            ),
          ]),
        ),
      ]);

  Widget _pencarian() => Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0x1AFFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: TextField(
          onChanged: (v) => setState(() => cari = v),
          style: _gaya(15, FontWeight.w400),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText: 'Cari',
            hintStyle: _gaya(15, FontWeight.w400, _variant),
            prefixIcon: const Icon(Icons.search, color: _variant),
            suffixIcon: IconButton(
              onPressed: _globe,
              icon: const Icon(Icons.language, color: Colors.white),
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      );

  Widget _banner() => Material(
        color: _kaca,
        shape: _bentuk(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => bukaBanner = !bukaBanner),
          onLongPress: _statusBerdua,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'JAGA ${namaA.toUpperCase()} & ${namaP.toUpperCase()} TETAP TERHUBUNG',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic),
                  ),
                ),
                Icon(bukaBanner ? Icons.expand_less : Icons.expand_more,
                    color: Colors.white),
              ]),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: double.infinity,
                  child: bukaBanner
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Jaga ruang nonton $namaA & $namaP tetap aktif dan sinkron tanpa jeda. Pastikan koneksi stabil agar kalian berdua selalu terhubung kapan saja.',
                            style: _gaya(14, FontWeight.w400, _variant),
                          ),
                        )
                      : null,
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _item(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final link = (data['link'] ?? '').toString();
    final judul = (data['judul'] ?? '').toString();
    final u = Uri.tryParse(link) ?? Uri();
    final id = _idYoutube(u);
    final kosong = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2E1854), Color(0xFF121438)],
        ),
      ),
      child: const Center(
          child: Icon(Icons.play_arrow_rounded, color: _variant, size: 34)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: _kaca,
        shape: _bentuk(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _bukaRuang(_Video(
                    id: d.id,
                    judul: judul,
                    platform: _sumber(u),
                    link: link,
                    thumb: _thumbUntuk(link, ''),
                  )),
          onLongPress: () => _hapus(d.reference),
          child: SizedBox(
            height: 96,
            child: Row(children: [
              Expanded(
                flex: 43,
                child: Stack(fit: StackFit.expand, children: [
                  if (id == null)
                    kosong
                  else
                    Image.network(
                      'https://img.youtube.com/vi/$id/mqdefault.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => kosong,
                    ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xB3000000),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(_sumber(u),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
              ),
              Expanded(
                flex: 57,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(judul,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _gaya(14, FontWeight.w400)),
                      Row(children: [
                        SizedBox(
                          width: 56,
                          height: 34,
                          child: Stack(children: [
                            Positioned(
                              left: 0,
                              child: _Avatar(
                                  huruf: _huruf(namaA),
                                  ukuran: 34,
                                  warna: _kEll,
                                  foto: fotoA),
                            ),
                            Positioned(
                              left: 22,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: _surface, width: 2),
                                ),
                                child: _Avatar(
                                    huruf: _huruf(namaP),
                                    ukuran: 34,
                                    warna: _kUbill,
                                    foto: fotoP),
                              ),
                            ),
                          ]),
                        ),
                        if (d.metadata.hasPendingWrites) ...const [
                          SizedBox(width: 8),
                          Icon(Icons.cloud_off_outlined,
                              color: _variant, size: 16),
                        ],
                      ]),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _daftar() {
    Widget info(String teks) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Text(teks,
              textAlign: TextAlign.center,
              style: _gaya(14, FontWeight.w400, _variant)),
        );
    if (_aliran == null) return info('Firebase belum tersambung.');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _aliran,
      builder: (_, s) {
        if (s.hasError) {
          return info(
              'Riwayat belum bisa dibuka. Cek Firestore dan Rules di Firebase.');
        }
        if (!s.hasData) return info('Memuat riwayat...');
        final semua = s.data!.docs
            .where((d) => (d.data()['judul'] ?? '')
                .toString()
                .toLowerCase()
                .contains(cari.toLowerCase()))
            .toList();
        if (semua.isEmpty) {
          return info(cari.isEmpty
              ? 'Belum ada riwayat nonton berdua. Tekan tombol + untuk mulai nonton bareng.'
              : 'Tidak ada riwayat tontonan yang cocok.');
        }
        return Column(children: semua.map(_item).toList());
      },
    );
  }

  /// Strip dua orang seperti deretan avatar di lobby Rave:
  /// Ell membuka panel aktivitas, Ubill membuka status berdua.
  Widget _orangStrip() {
    Widget orang(String nama, List<Color> warna, String foto, Color titik,
        VoidCallback ketuk) =>
        GestureDetector(
          onTap: ketuk,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              _Avatar(huruf: _huruf(nama), ukuran: 52, warna: warna, foto: foto),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: titik,
                    shape: BoxShape.circle,
                    border: Border.all(color: _surface, width: 2),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(nama,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _gaya(12, FontWeight.w500)),
          ]),
        );
    return Row(children: [
      orang(namaA, _kEll, fotoA, _cyan, _aktivitas),
      const SizedBox(width: 18),
      orang(namaP, _kUbill, fotoP, _online, _statusBerdua),
    ]);
  }

  /// Kartu sumber cepat ala ketukan sumber di lobby Rave:
  /// membuka halaman platform langsung tanpa lewat pemilih.
  Widget _kartuSumber() {
    Widget kartu(_Platform p, Widget lambang, String sub, VoidCallback aksi) => Expanded(
          child: SizedBox(
            height: 88,
            child: Material(
              color: _kaca,
              shape: _bentuk(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: aksi,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        lambang,
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.nama, style: _gaya(14, FontWeight.w700)),
                              Text(sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _gaya(11, FontWeight.w400, _variant)),
                            ]),
                      ]),
                ),
              ),
            ),
          ),
        );
    final yt =
        _semuaPlatform.firstWhere((p) => p.id == 'youtube', orElse: () => _semuaPlatform.first);
    final nf =
        _semuaPlatform.firstWhere((p) => p.id == 'netflix', orElse: () => _semuaPlatform.first);
    return Row(children: [
      kartu(
        yt,
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFFF0033),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.play_arrow_rounded,
              color: Colors.white, size: 24),
        ),
        'Jelajah & cari video',
        () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const _GotubePage())),
      ),
      const SizedBox(width: 12),
      kartu(
        nf,
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _outlineVar),
          ),
          child: const Text('N',
              style: TextStyle(
                  color: _danger,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1)),
        ),
        'Pakai akun Netflix kamu',
        () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => _PlatformPage(
                    platform: nf, dariRuang: false, rayAktif: rayAktif))),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: _surface,
        child: Stack(children: [
          _latarRay(rayAktif),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                _kepala(),
                const SizedBox(height: 16),
                _pencarian(),
                const SizedBox(height: 16),
                _banner(),
                _bannerGabung(),
                const SizedBox(height: 16),
                _orangStrip(),
                const SizedBox(height: 16),
                _kartuSumber(),
                const SizedBox(height: 24),
                Row(children: [
                  const Icon(Icons.public, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Text('Riwayat', style: _gaya(15, FontWeight.w500)),
                ]),
                const SizedBox(height: 12),
                _daftar(),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              heroTag: 'tambahNonton',
              backgroundColor: Colors.white,
              foregroundColor: _surface,
              shape: const CircleBorder(),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PemilihPlatformPage()),
                );
              },
              child: const Icon(Icons.add),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Avatar

class _Avatar extends StatelessWidget {
  final String huruf;
  final double ukuran;
  final List<Color> warna;

  /// Path foto dari tab Profil. Kalau fotonya ada, foto itu yang tampil.
  final String foto;
  const _Avatar(
      {required this.huruf,
      required this.ukuran,
      required this.warna,
      this.foto = ''});

  @override
  Widget build(BuildContext context) {
    final adaFoto = foto.isNotEmpty && File(foto).existsSync();
    if (adaFoto) {
      return Container(
        width: ukuran,
        height: ukuran,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: ClipOval(
          child: Image.file(File(foto), fit: BoxFit.cover),
        ),
      );
    }
    return Container(
      width: ukuran,
      height: ukuran,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: warna,
        ),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Text(huruf,
          style: TextStyle(
              color: Colors.white,
              fontSize: ukuran * 0.45,
              fontWeight: FontWeight.w700)),
    );
  }
}

/// Latar halaman nonton: animasi Ray, atau polos kalau tema latar
/// di Pengaturan dipilih "Gelap Pekat".
Widget _latarRay(bool aktif) => aktif
    ? const Positioned.fill(child: RepaintBoundary(child: _RayBackground()))
    : const Positioned.fill(child: ColoredBox(color: _surface));

// ------------------------------------------------------- Latar belakang "Ray"

class _Orb {
  final double x, y, r, a;
  final int cr, cg, cb;
  const _Orb(this.x, this.y, this.r, this.cr, this.cg, this.cb, this.a);
}

// Posisi & warna cahaya latar dari referensi HTML (launcher):
// biru #1D28C2 kanan-atas, indigo #26237A kiri-atas, ungu #4E1F6E kanan,
// teal #1E6291 tengah, amber #A86416 kiri-bawah, ungu tua #231542 kanan-bawah.
const _orbs = [
  _Orb(359, 88, 205, 29, 40, 194, 0.85),
  _Orb(31, 124, 195, 38, 35, 122, 0.8),
  _Orb(328, 354, 200, 78, 31, 110, 0.75),
  _Orb(179, 566, 205, 30, 98, 145, 0.7),
  _Orb(23, 849, 215, 168, 100, 22, 0.75),
  _Orb(359, 831, 210, 35, 21, 66, 0.85),
];

const _refract = [
  Color(0xFF00CDFF),
  Color(0xFFFF7D23),
  Color(0xFFFFCD55),
  Color(0xFFFF5596),
  Color(0xFFAA5FFA),
];

class _Bead {
  final double x, y, r, a;
  final int ci;
  const _Bead(this.x, this.y, this.r, this.ci, this.a);
}

class _Drop {
  double x, y;
  final double r, v, ph, len;
  final bool blob;
  _Drop(this.x, this.y, this.r, this.v, this.ph, this.len, this.blob);
}

class _RayWorld {
  final Random rnd = Random(7);
  final List<_Bead> beads = [];
  final List<_Drop> drops = [];
  double t = 0;

  _RayWorld() {
    for (var i = 0; i < 115; i++) {
      beads.add(_Bead(
        rnd.nextDouble() * 390,
        rnd.nextDouble() * 884,
        1.2 + rnd.nextDouble() * 2.6,
        rnd.nextInt(5),
        0.18 + rnd.nextDouble() * 0.3,
      ));
    }
    for (var i = 0; i < 18; i++) {
      final blob = i >= 15;
      final r = blob ? 9 + rnd.nextDouble() * 5 : 3 + rnd.nextDouble() * 5;
      drops.add(_Drop(
        rnd.nextDouble() * 390,
        rnd.nextDouble() * 884,
        r,
        0.12 + rnd.nextDouble() * 0.35,
        rnd.nextDouble() * 6.28,
        blob ? 16 : 10 + rnd.nextDouble() * 26,
        blob,
      ));
    }
    for (var i = 0; i < 190; i++) {
      step();
    }
  }

  void step() {
    t += 1;
    for (final d in drops) {
      d.y += d.v;
      d.x += sin(t * 0.01 + d.ph) * 0.08;
      if (d.y - d.r > 884 + 40) {
        d.y = -30;
        d.x = rnd.nextDouble() * 390;
      }
    }
  }
}

class _RayPainter extends CustomPainter {
  final _RayWorld w;
  _RayPainter(this.w, ValueNotifier<int> tick) : super(repaint: tick);

  @override
  void paint(Canvas c, Size s) {
    final full = Offset.zero & s;
    // Dasar referensi: #161438 -> #0E102C -> #120C29.
    c.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF161438), Color(0xFF0E102C), Color(0xFF120C29)],
        ).createShader(full),
    );

    final k = max(s.width / 390, s.height / 884);
    c.save();
    c.translate((s.width - 390 * k) / 2, (s.height - 884 * k) / 2);
    c.scale(k);

    // Cahaya radial elips yang bergerak pelan (pusat bergeser sinusoid,
    // radius bernapas) supaya latar terasa hidup seperti aurora.
    final t = w.t;
    for (var i = 0; i < _orbs.length; i++) {
      final o = _orbs[i];
      final cx = o.x + sin(t * 0.0035 + i * 1.7) * 26;
      final cy = o.y + cos(t * 0.0028 + i * 2.3) * 20;
      final r = o.r * (1 + 0.07 * sin(t * 0.002 + i * 2.1));
      final pusat = Offset(cx, cy);
      c.save();
      c.translate(pusat.dx, pusat.dy);
      c.scale(1.45, 0.8);
      c.translate(-pusat.dx, -pusat.dy);
      c.drawCircle(
        pusat,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.fromRGBO(o.cr, o.cg, o.cb, o.a),
            Color.fromRGBO(o.cr, o.cg, o.cb, 0),
          ]).createShader(Rect.fromCircle(center: pusat, radius: r)),
      );
      c.restore();
    }

    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Latar hitam pekat bermesh halus ala Rave: dasar #000 dengan gradasi
/// diagonal sangat gelap + cahaya radial samar, dipakai di pemilih
/// platform, jelajah, dan ruang supaya tidak ada kilatan putih.
class _RaveMeshBackground extends StatelessWidget {
  const _RaveMeshBackground({super.key});

  @override
  Widget build(BuildContext context) {
    Widget cahaya(Color warna, Alignment titik, double radius) =>
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: titik,
                radius: radius,
                colors: [
                  warna.withValues(alpha: 0.16),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        );
    return Container(
      color: Colors.black,
      child: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.black,
                  Color(0xFF05050D),
                  Colors.black,
                ],
              ),
            ),
          ),
        ),
        cahaya(const Color(0xFF312E81), const Alignment(-0.8, -0.9), 1.1),
        cahaya(const Color(0xFF500724), const Alignment(0.9, 1.0), 1.0),
        cahaya(const Color(0xFF0F172A), const Alignment(0.8, -0.6), 0.9),
      ]),
    );
  }
}

/// Latar blur berat dari thumbnail video (acuan): gambar diburamkan lalu
/// digelapkan gradien supaya teks selalu terbaca. Tanpa thumbnail:
/// gradien abu lembut. Berfade halus saat video berganti.
class _LatarBlurVideo extends StatelessWidget {
  final String? thumbUrl;
  const _LatarBlurVideo({super.key, this.thumbUrl});

  @override
  Widget build(BuildContext context) {
    final url = thumbUrl ?? '';
    Widget isi;
    if (url.isEmpty) {
      isi = Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A5058), Color(0xFF262A30)],
          ),
        ),
      );
    } else {
      isi = ClipRect(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Transform.scale(
            scale: 1.3,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFF33373E)),
            ),
          ),
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: SizedBox.expand(key: ValueKey(url), child: isi),
      ),
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.32),
                Colors.black.withValues(alpha: 0.46),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Animasi lompat ±10 detik: ikon panah melingkar berputar searah
/// lompatan (gaya Rave), muncul di sisi ketukan selama label tampil.
class _LompatAnimasi extends StatefulWidget {
  final bool mundur;
  final String label;
  const _LompatAnimasi({required this.mundur, required this.label});
  @override
  State<_LompatAnimasi> createState() => _LompatAnimasiState();
}

class _LompatAnimasiState extends State<_LompatAnimasi>
    with SingleTickerProviderStateMixin {
  late final AnimationController _putar;
  late final Animation<double> _turns;

  @override
  void initState() {
    super.initState();
    _putar = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550))
      ..repeat();
    _turns = Tween<double>(begin: 0, end: widget.mundur ? -1.0 : 1.0)
        .animate(CurvedAnimation(parent: _putar, curve: Curves.linear));
  }

  @override
  void dispose() {
    _putar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: RotationTransition(
          turns: _turns,
          child: Icon(
            widget.mundur ? Icons.replay_10 : Icons.forward_10,
            size: 40,
            color: Colors.white,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(widget.label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
          )),
    ]);
  }
}

/// Loader lingkaran transparan dengan titik putih berdenyut (acuan 1D).
class _LoaderNadi extends StatefulWidget {
  final double ukuran;
  const _LoaderNadi({super.key, this.ukuran = 56});

  @override
  State<_LoaderNadi> createState() => _LoaderNadiState();
}

class _LoaderNadiState extends State<_LoaderNadi>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ger = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 850))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _ger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.ukuran,
      height: widget.ukuran,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.35), width: 1.5),
          ),
        ),
        AnimatedBuilder(
          animation: _ger,
          builder: (_, __) => Transform.scale(
            scale: 0.55 + 0.45 * _ger.value,
            child: Container(
              width: 11,
              height: 11,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Loader kotak-kotak warna-warni ala animasi pemuatan Rave,
/// dibuat ulang sebagai widget Flutter biasa.
class _LoaderKotak extends StatefulWidget {
  final double ukuran;
  const _LoaderKotak({super.key, this.ukuran = 40});

  @override
  State<_LoaderKotak> createState() => _LoaderKotakState();
}

class _LoaderKotakState extends State<_LoaderKotak>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ger = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 720))
    ..repeat();

  static const _warna = [
    Color(0xFFFFC61A),
    Color(0xFFFF5449),
    Color(0xFFB44DFF),
    Color(0xFF38BDF8),
    Color(0xFF2ECC71),
  ];

  @override
  void dispose() {
    _ger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uk = widget.ukuran;
    return SizedBox(
      width: uk * 2.7,
      height: uk * 1.5,
      child: AnimatedBuilder(
        animation: _ger,
        builder: (_, __) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 5; i++)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: uk * 0.07),
                  child: Builder(builder: (_) {
                    var f = (_ger.value - i * 0.13) % 1.0;
                    if (f < 0) f += 1.0;
                    final naik = f < 0.5 ? f * 2 : 2 - f * 2;
                    return Transform.translate(
                      offset: Offset(0, -naik * uk * 0.42),
                      child: Transform.rotate(
                        angle: (naik - 0.5) * 0.5,
                        child: Container(
                          width: uk * 0.44,
                          height: uk * 0.44,
                          decoration: BoxDecoration(
                            color: _warna[i],
                            borderRadius: BorderRadius.circular(uk * 0.09),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RayBackground extends StatefulWidget {
  const _RayBackground();

  @override
  State<_RayBackground> createState() => _RayBackgroundState();
}

class _RayBackgroundState extends State<_RayBackground>
    with SingleTickerProviderStateMixin {
  final _RayWorld _w = _RayWorld();
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);
  late final Ticker _ticker;
  Duration _akhir = Duration.zero;
  double _sisa = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration e) {
    final dt = (e - _akhir).inMicroseconds / 1000.0;
    _akhir = e;
    _sisa += dt;
    var n = 0;
    while (_sisa >= 16.67 && n < 4) {
      _w.step();
      _sisa -= 16.67;
      n++;
    }
    if (_sisa > 50) _sisa = 0;
    if (n > 0) _tick.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
        child: CustomPaint(painter: _RayPainter(_w, _tick)),
      );
}

// ------------------------------------------------------------- Globe "ID"

class _GlobeOverlay extends StatefulWidget {
  const _GlobeOverlay();

  @override
  State<_GlobeOverlay> createState() => _GlobeOverlayState();
}

class _GlobeOverlayState extends State<_GlobeOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              color: const Color(0x80121212),
              child: SafeArea(
                child: Column(children: [
                  // Pil status wilayah di atas, sama seperti desain.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: _danger,
                            shape: BoxShape.circle,
                          ),
                          child: const Text('ID',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text('Indonesia',
                                style: _gaya(14, FontWeight.w400))),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 256,
                    height: 256,
                    child: Stack(alignment: Alignment.center, children: [
                      AnimatedBuilder(
                        animation: _c,
                        builder: (_, __) => CustomPaint(
                          painter: _GlobePainter(_c.value * 2 * pi),
                          size: const Size(256, 256),
                        ),
                      ),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 10,
                            height: 10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _GlobePainter extends CustomPainter {
  final double rot;
  _GlobePainter(this.rot);

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final pusat = Offset(r, r);
    c.drawCircle(
      pusat,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFF3A3F9E), Color(0xFF14163F)],
        ).createShader(Rect.fromCircle(center: pusat, radius: r)),
    );
    final garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x55FFFFFF);
    for (var k = 0; k < 6; k++) {
      final a = rot + k * pi / 6;
      final lebar = (r * cos(a)).abs();
      c.drawOval(
          Rect.fromCenter(center: pusat, width: lebar * 2, height: r * 2),
          garis);
    }
    for (final lat in const [-60, -30, 0, 30, 60]) {
      final rad = lat * pi / 180;
      final y = pusat.dy + r * sin(rad);
      final hw = r * cos(rad);
      c.drawLine(Offset(pusat.dx - hw, y), Offset(pusat.dx + hw, y), garis);
    }
    c.drawCircle(
      pusat,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x99FFFFFF),
    );
    final titik = Offset(pusat.dx + r * 0.25, pusat.dy + r * 0.1);
    c.drawCircle(titik, 9, Paint()..color = const Color(0x55FF4D8D));
    c.drawCircle(titik, 4, Paint()..color = _rose);
  }

  @override
  bool shouldRepaint(covariant _GlobePainter old) => old.rot != rot;
}

// ------------------------------------------------------- Pemilih Platform

class _Platform {
  final String id;
  final String nama;
  final String domain;

  /// URL awal yang langsung dibuka di WebView internal saat kartu diketuk.
  /// Kosong = halaman bawaan (playlist, likes, dll).
  final String urlAwal;
  const _Platform(this.id, this.nama, this.domain, [this.urlAwal = '']);
}

/// 18 platform persis urutan & domainnya dari Pemilih Platform HTML.
const _semuaPlatform = [
  _Platform('youtube', 'YouTube', 'm.youtube.com', 'https://m.youtube.com'),
  _Platform('x', 'X', 'x.com', 'https://x.com'),
  _Platform('soundcloud', 'SOUNDCLOUD', 'm.soundcloud.com', 'https://m.soundcloud.com'),
  _Platform('netflix', 'NETFLIX', 'netflix.com/id/login', 'https://www.netflix.com'),
  _Platform('prime', 'prime', 'primevideo.com', 'https://www.primevideo.com'),
  _Platform('disney', 'Disney+', 'disneyplus.com', 'https://www.disneyplus.com'),
  _Platform('hbomax', 'HBOmax', 'max.com', 'https://www.max.com'),
  _Platform('crunchyroll', 'Crunchyroll', 'crunchyroll.com', 'https://www.crunchyroll.com'),
  _Platform('tubi', 'tubi', 'tubitv.com', 'https://tubitv.com'),
  _Platform('twitch', 'twitch', 'm.twitch.tv', 'https://m.twitch.tv'),
  _Platform('playlist', 'Playlist', 'Tersimpan Berdua'),
  _Platform('drive', 'Drive', 'Penyimpanan Cloud', 'https://drive.google.com'),
  _Platform('photos', 'Photos', 'Galeri Video Berdua', 'https://photos.google.com'),
  _Platform('web', 'WEB', 'Browser Bebas', 'https://www.google.com'),
  _Platform('mixdj', 'raveDJ', 'music.dj'),
  _Platform('karaoke', 'Karaoke', 'Nyanyi Berdua'),
  _Platform('live', 'LIVE', 'Siaran Langsung'),
  _Platform('likes', 'Likes', 'Video Disukai'),
  _Platform('history', 'History', 'Riwayat Tontonan'),
];


/// User-agent Chrome Mobile terbaru. Banyak layanan (Netflix, Disney+,
/// Prime Video) menolak WebView dengan UA bawaan yang ketinggalan zaman:
/// videonya hitam walau sudah login (layar hitam DRM). UA modern membuka jalan.
const _uaChromeMobile =
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.6778.204 Mobile Safari/537.36';

/// UA Chrome Desktop khusus layanan streaming DRM (Netflix, Prime Video,
/// Disney+, HBO Max, Crunchyroll). Layanan-layanan ini menolak WebView
/// (ada penanda "; wv") lalu menendang user ke aplikasi lewat intent://
/// yang berakhir error ERR_UNKNOWN_URL_SCHEME. Tanpa penanda itu, situs
/// menyajikan pemutar web biasa.
const _uaDesktop =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

/// UA per platform: desktop untuk streaming DRM, mobile untuk sisanya
/// (YouTube/Twitch mobile tetap enak dilihat di layar ponsel).
String _uaUntukPlatform(String platId) {
  switch (platId) {
    case 'netflix':
    case 'prime':
    case 'disney':
    case 'hbomax':
    case 'crunchyroll':
    case 'tubi':
      return _uaDesktop;
    default:
      return _uaChromeMobile;
  }
}

/// Skema URL yang boleh dimuat WebView. intent://, market://, nflx://,
/// tel:, mailto: dkk diblokir dengan NavigationDecision.prevent supaya
/// tidak pernah muncul ERR_UNKNOWN_URL_SCHEME dan user tetap di dalam
/// aplikasi. about/blob/data/javascript tetap diizinkan karena dipakai
/// halaman login & pemutar, bukan navigasi keluar.
bool _skemaDiizinkan(String url) {
  final skema = Uri.tryParse(url)?.scheme.toLowerCase() ?? '';
  switch (skema) {
    case 'http':
    case 'https':
    case 'about':
    case 'blob':
    case 'data':
    case 'javascript':
      return true;
    default:
      return false;
  }
}

/// Izinkan cookie pihak ketiga supaya sesi login layanan streaming tetap
/// nyangkut. API-nya khusus Android; diam-diam dilewati bila tak tersedia
/// atau WebView-nya belum dibuat.
Future<void> _izinkanCookiePihakKetiga(WebViewController c) async {
  try {
    final plat = c.platform;
    if (plat is AndroidWebViewController) {
      final manajer = WebViewCookieManager().platform;
      if (manajer is AndroidWebViewCookieManager) {
        await manajer.setAcceptThirdPartyCookies(plat, true);
      }
    }
  } catch (_) {}
}

/// Boleh navigasi: hanya skema web, dan cegah redirect otomatis ke
/// halaman logout/signout yang tidak diminta user (anti terlempar sesi).
bool _bolehNavigasi(String url) {
  if (!_skemaDiizinkan(url)) return false;
  final u = url.toLowerCase();
  if (u.contains('/logout') || u.contains('/signout')) return false;
  return true;
}

final _kanalCookieFlush = MethodChannel('ellubill/cookieflush');

/// Minta WebView native menyimpan cookie ke disk sekarang juga supaya
/// sesi login YouTube/Netflix persisten (anti-logout). Kanal native
/// disuntik workflow build; dilewati diam-diam bila tidak tersedia.
Future<void> _flushCookie() async {
  try {
    await _kanalCookieFlush.invokeMethod<void>('flush');
  } catch (_) {}
}

/// JavaScript yang disuntik ke semua WebView nobar: memantau <video>/<audio>
/// (play, pause, waiting/buffering, seek, timeupdate berkala) lalu melapor
/// ke Flutter lewat JavaScriptChannel `SyncBridge`. Juga memasang
/// `window.__ellCtrl(cmd, detik)` supaya Flutter bisa play/pause/seek jauh.
const _jsSinkron = r'''
(function () {
  if (window.__ellSync) return;
  window.__ellSync = true;
  function elemen() {
    return document.querySelector('video') || document.querySelector('audio');
  }
  function iklanAktif() {
    try {
      return !!document.querySelector('.ad-showing, .ytp-ad-player-module, #video-ads, .ad-interrupting, .ytp-ad-module');
    } catch (e) { return false; }
  }
  function namaChannel() {
    try {
      var sels = ['#channel-name a', 'yt-formatted-string#owner.ytd-watch-metadata a', '#owner-name a', 'ytd-channel-name a'];
      for (var i = 0; i < sels.length; i++) {
        var el = document.querySelector(sels[i]);
        if (el && el.textContent && el.textContent.trim()) return el.textContent.trim();
      }
    } catch (e) {}
    return '';
  }
  function kirim(ev) {
    try {
      var v = elemen();
      SyncBridge.postMessage(JSON.stringify({
        event: ev,
        media: !!v,
        playing: !!v && !v.paused && !v.ended,
        buffering: !!v && v.readyState < 3,
        position: v && isFinite(v.currentTime) ? v.currentTime : 0,
        duration: v && isFinite(v.duration) ? v.duration : 0,
        muted: !!v && v.muted,
        volume: v ? Math.round((v.volume || 0) * 100) : 80,
        rate: v ? (v.playbackRate || 1) : 1,
        title: document.title || '',
        url: location.href,
        ad: iklanAktif(),
        videoError: v && v.error ? (v.error.code || 0) : 0,
        author: namaChannel()
      }));
    } catch (e) {}
  }
  var terakhir = 0;
  document.addEventListener('play', function () { kirim('play'); }, true);
  document.addEventListener('pause', function () { kirim('pause'); }, true);
  document.addEventListener('waiting', function () { kirim('waiting'); }, true);
  document.addEventListener('playing', function () { kirim('playing'); }, true);
  document.addEventListener('seeked', function () { kirim('seek'); }, true);
  document.addEventListener('timeupdate', function () {
    var kini = Date.now();
    if (kini - terakhir > 2000) { terakhir = kini; kirim('timeupdate'); }
  }, true);
  setInterval(function () { kirim('tick'); }, 5000);
  window.__ellCtrl = function (cmd, detik) {
    var v = elemen();
    if (!v) return 'no-video';
    if (cmd === 'play') {
      var pr = v.play();
      if (pr && pr.catch) pr.catch(function () {});
    } else if (cmd === 'pause') {
      v.pause();
    } else if (cmd === 'seek') {
      try { v.currentTime = detik; } catch (e) {}
    } else if (cmd === 'volume') {
      try { v.volume = Math.max(0, Math.min(1, detik / 100)); } catch (e) {}
    } else if (cmd === 'mute') {
      try { v.muted = detik > 0; } catch (e) {}
    } else if (cmd === 'rate') {
      try { v.playbackRate = detik; } catch (e) {}
    } else if (cmd === 'cc') {
      try {
        var b = document.querySelector('[data-uia="player-settings-button"]');
        if (!b) b = document.querySelector('button[aria-label*="Audio" i], button[aria-label*="Subtitle" i]');
        if (b) b.click();
      } catch (e) {}
    }
    return 'ok';
  };
  kirim('init');
})();
''';

/// Label kualitas IFrame YouTube untuk chip di pengaturan.
String _labelKualitasYt(String q) {
  switch (q) {
    case 'hd2160':
      return '2160p';
    case 'hd1440':
      return '1440p';
    case 'hd1080':
      return '1080p';
    case 'hd720':
      return '720p';
    case 'large':
      return '480p';
    case 'medium':
      return '360p';
    case 'small':
      return '240p';
    case 'tiny':
      return '144p';
    case 'auto':
      return 'Otomatis';
    default:
      return q;
  }
}

/// Kode kecil untuk __ellCtrl('quality', kode): 0 = otomatis.
const _daftarKualitasYt = [
  'hd2160',
  'hd1440',
  'hd1080',
  'hd720',
  'large',
  'medium',
  'small',
  'tiny',
];

int _kodeKualitasYt(String q) => _daftarKualitasYt.indexOf(q) + 1;

/// Halaman pemutar YouTube berbasis IFrame API (§5): embed dengan
/// baseUrl + origin youtube.com, playsinline, controls/modestbranding/
/// rel dimatikan. Kontrol lewat window.__ellCtrl yang sama dengan jalur
/// web generik; laporan status lewat SyncBridge ke _dariYt.
String _htmlPlayerYtIframe(
    String videoId, double mulai, double rate, int volume) {
  final vid = videoId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  final m = mulai.isFinite && mulai > 0 ? mulai : 0.0;
  final r = rate.isFinite && rate > 0 ? rate : 1.0;
  return '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<style>html,body{margin:0;padding:0;background:#000;width:100%;height:100%;overflow:hidden}#player,iframe{width:100%!important;height:100%!important;border:0;display:block}</style>
</head>
<body>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var __vid = '$vid';
var __mulai = $m;
var __rate = $r;
var __vol = $volume;
var player = null;
var siap = false;
function kirim(ev) {
  try {
    var st = -1;
    var k = [];
    var q = '';
    if (player) {
      try { st = player.getPlayerState(); } catch (e) {}
      try { k = player.getAvailableQualityRange() || []; } catch (e) {}
      try { q = player.getPlaybackQuality() || ''; } catch (e) {}
    }
    SyncBridge.postMessage(JSON.stringify({
      event: ev,
      media: !!player,
      playing: st === 1,
      buffering: st === 3,
      position: player && player.getCurrentTime ? (player.getCurrentTime() || 0) : 0,
      duration: player && player.getDuration ? (player.getDuration() || 0) : 0,
      muted: player && player.isMuted ? player.isMuted() : false,
      volume: player && player.getVolume ? Math.round(player.getVolume()) : __vol,
      rate: player && player.getPlaybackRate ? (player.getPlaybackRate() || 1) : 1,
      qualities: k,
      quality: q,
      title: '',
      url: 'https://www.youtube.com/watch?v=' + __vid,
      ad: false,
      videoError: 0,
      author: ''
    }));
  } catch (e) {}
}
function onYouTubeIframeAPIReady() {
  player = new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: __vid,
    playerVars: {
      playsinline: 1,
      controls: 0,
      modestbranding: 1,
      rel: 0,
      origin: 'https://www.youtube.com',
      enablejsapi: 1
    },
    events: {
      onReady: function (e) {
        siap = true;
        try { e.target.setVolume(__vol); } catch (err) {}
        try { e.target.setPlaybackRate(__rate); } catch (err) {}
        if (__mulai > 0) { try { e.target.seekTo(__mulai, true); } catch (err) {} }
        try { e.target.playVideo(); } catch (err) {}
        kirim('ready');
      },
      onStateChange: function (e) { kirim('state' + e.data); },
      onPlaybackQualityChange: function () { kirim('quality'); },
      onPlaybackRateChange: function () { kirim('rate'); },
      onError: function (e) { kirim('error' + (e.data || 0)); }
    }
  });
}
window.__ellCtrl = function (cmd, detik) {
  if (!siap || !player) return 'not-ready';
  try {
    if (cmd === 'play') { player.playVideo(); }
    else if (cmd === 'pause') { player.pauseVideo(); }
    else if (cmd === 'seek') { player.seekTo(detik, true); }
    else if (cmd === 'volume') { player.setVolume(Math.max(0, Math.min(100, detik))); }
    else if (cmd === 'mute') { if (detik > 0) { player.mute(); } else { player.unMute(); } }
    else if (cmd === 'rate') { player.setPlaybackRate(detik); }
    else if (cmd === 'quality') {
      var daftar = ['default','hd2160','hd1440','hd1080','hd720','large','medium','small','tiny'];
      var qq = daftar[Math.round(detik)] || 'default';
      if (player.setPlaybackQualityRange) player.setPlaybackQualityRange(qq);
    }
    else if (cmd === 'cc') {
      try {
        if (detik > 0) { player.setOption('captions', 'track', { languageCode: 'id' }); }
        else { player.setOption('captions', 'track', {}); }
      } catch (e) {}
    }
  } catch (e) {}
  return 'ok';
};
setInterval(function () { kirim('tick'); }, 1000);
</script>
</body>
</html>
''';
}

/// Sembunyikan slot iklan feed YouTube (beranda/penelusuran) dan banner
/// iklan pada pemutar. Ini hanya menyembunyikan wadah iklan tampilan;
/// iklan video di elemen <video> (pre-roll) tetap diputar apa adanya —
/// statusnya dilaporkan _jsSinkron (field ad) supaya sinkron menahan
/// diri selama iklan, dan sentuhan saat iklan diteruskan ke pemutar
/// asli (tombol Lewati iklan bisa diketuk pengguna).
const _jsSembunyiIklanFeed = r'''
(function () {
  var styleId = 'ell-sembunyi-iklan-yt';
  function pasang() {
    if (document.getElementById(styleId)) return;
    var s = document.createElement('style');
    s.id = styleId;
    s.textContent =
      'ytm-ad-slot-renderer, .ad-slot-renderer, .ad-badge { display: none !important; }' +
      '.ytp-ad-overlay-container, .ytp-ad-text-overlay { display: none !important; }';
    (document.head || document.documentElement).appendChild(s);
  }
  function iklanAsli(el) {
    // Hanya sembunyikan bila iklannya BENAR-BENAR tampil (badge
    // berteks atau slot terisi). Elemen iklan kosong yang dicap
    // Polymer ke semua item tidak boleh menyembunyikan seluruh feed.
    var b = el.querySelector('.ad-badge');
    if (b && b.textContent && b.textContent.trim().length > 0) return true;
    var sl = el.querySelector('ytm-ad-slot-renderer, .ad-slot-renderer');
    if (sl && sl.children.length > 0 && sl.offsetHeight > 0) return true;
    return false;
  }
  function bersih() {
    try {
      var calon = document.querySelectorAll('ytm-rich-item-renderer, ytm-video-with-context-renderer');
      for (var i = 0; i < calon.length; i++) {
        var el = calon[i];
        if (iklanAsli(el)) {
          if (el.style.display !== 'none') el.style.display = 'none';
        }
      }
    } catch (e) {}
  }
  function jalan() { pasang(); bersih(); }
  jalan();
  if (!window.__ellIklanObs) {
    window.__ellIklanObs = true;
    var t = null;
    var obs = new MutationObserver(function () {
      if (t) clearTimeout(t);
      t = setTimeout(jalan, 300);
    });
    try { obs.observe(document.documentElement, { childList: true, subtree: true }); } catch (e) {}
  }
})();
''';

/// CSS tema gelap transparan YouTube mobile (§4 master): disuntik di
/// jelajah m.youtube pada onPageStarted & onPageFinished supaya halaman
/// bersih (chip kategori & banner promo hilang, kontainer transparan
/// di atas mesh hitam, nav atas/bawah glass blur, teks putih).
/// TIDAK disuntik di ruang (pemutar YouTube kini IFrame tersendiri).
const _jsTemaYoutube = r'''
(function () {
  var styleId = 'ell-tema-yt';
  function pasang() {
    var lama = document.getElementById(styleId);
    if (lama) return;
    var s = document.createElement('style');
    s.id = styleId;
    s.textContent =
      'html { color-scheme: dark !important; }' +
      '#video-title, .video-title, .title, yt-formatted-string, span {' +
      'color: #FFFFFF !important; }' +
      'html, body, ytd-app, ytd-page-manager, #page-manager, ytm-app,' +
      'ytm-page-header-renderer,' +
      'ytm-section-list-renderer, ytm-item-section-renderer,' +
      'ytm-browse, ytm-rich-grid-renderer, ytm-pivot-bar-renderer,' +
      'ytm-video-with-context-renderer, ytm-shelf-renderer,' +
      'ytm-horizontal-list-renderer, #content, #contents {' +
      'background: #0f0f0f !important;' +
      'background-color: #0f0f0f !important; color: #FFFFFF !important; }' +
      'ytm-feed-filter-chip-bar-renderer, .chip-bar-container,' +
      '.chip-bar-renderer, ytm-chip-cloud-renderer, .sticky-player,' +
      '.mobile-topbar-header-content, ytm-mealbar-promo-renderer,' +
      'ytm-promoted-sparkles-web-renderer, #header-bar, .smartbanner {' +
      'display: none !important; height: 0 !important;' +
      'opacity: 0 !important; pointer-events: none !important; }' +
      'ytm-pivot-bar-renderer, ytm-mobile-topbar-renderer {' +
      'background: rgba(15, 15, 25, 0.92) !important;' +
      'border: none !important; border-top: none !important; }' +
      'body, ytm-app, a, span, div, p, h1, h2, h3, .title,' +
      '.yt-core-attributed-string { color: #FFFFFF !important; }' +
      '.metadata, .yt-core-attributed-string a {' +
      'color: rgba(255, 255, 255, 0.72) !important; }' +
      'ytm-pivot-bar-renderer svg, ytm-pivot-bar-renderer svg *,' +
      'ytm-mobile-topbar-renderer svg, ytm-mobile-topbar-renderer svg * {' +
      'fill: #FFFFFF !important; color: #FFFFFF !important; }';
    (document.head || document.documentElement).appendChild(s);
  }
  pasang();
  if (!window.__ellTemaObs) {
    window.__ellTemaObs = true;
    var t = null;
    var obs = new MutationObserver(function () {
      if (t) clearTimeout(t);
      t = setTimeout(pasang, 250);
    });
    try {
      obs.observe(document.head || document.documentElement,
          { childList: true });
    } catch (e) {}
  }
})();
''';

/// Tema gelap untuk YouTube DESKTOP (www.youtube.com): pakai mode
/// gelap asli YouTube (atribut `dark` di <html> mengaktifkan variabel
/// warna bawaannya) ditambah CSS abu gelap #0f0f0f yang konservatif —
/// tidak menyembunyikan elemen feed apa pun, hanya mewarnai latar
/// dan teks. Aman untuk feed desktop yang datang dari server.
const _jsTemaGelapDesktop = r'''
(function () {
  function pasangDark() {
    try {
      if (!document.documentElement.hasAttribute('dark')) {
        document.documentElement.setAttribute('dark', '');
      }
    } catch (e) {}
    if (document.getElementById('ell-tema-desktop')) return;
    var s = document.createElement('style');
    s.id = 'ell-tema-desktop';
    s.textContent =
      'html { color-scheme: dark !important; }' +
      'html, body, ytd-app, ytd-page-manager, #page-manager {' +
      'background: transparent !important;' +
      'background-color: transparent !important;' +
      'color: #f1f1f1 !important; }' +
      'body { padding-bottom: 66px !important; }' +
      'ytd-masthead, #masthead-container {' +
      'background: rgba(15, 15, 25, 0.82) !important;' +
      'background-color: rgba(15, 15, 25, 0.82) !important;' +
      'backdrop-filter: blur(6px) !important;' +
      '-webkit-backdrop-filter: blur(6px) !important;' +
      'color: #ffffff !important; }' +
      '#title, #video-title, .title, ytd-rich-grid-media h3,' +
      'ytd-video-renderer #video-title, .yt-core-attributed-string {' +
      'color: #ffffff !important; }' +
      '#metadata, .metadata, ytd-video-meta-block, #byline {' +
      'color: #aaaaaa !important; }' +
      'ytd-feed-filter-chip-bar-renderer, #chip-bar {' +
      'display: none !important; height: 0 !important;' +
      'opacity: 0 !important; }' +
      'ytd-masthead #guide-button, ytd-masthead ytd-voice-search-button,' +
      'ytd-masthead #voice-search-button, ytd-masthead #avatar-btn,' +
      'ytd-masthead #signin, ytd-masthead ytd-button-renderer#signin,' +
      'ytd-masthead ytd-notification-topbar-button-renderer,' +
      'ytd-masthead ytd-topbar-menu-button-renderer,' +
      'ytd-masthead #create-button, ytd-masthead #menu-button {' +
      'display: none !important; }' +
      'ytd-searchbox .search-icon { display: none !important; }' +
      'ytd-masthead #inner-container {' +
      'padding-left: 54px !important; }' +
      'ytd-topbar-logo-renderer, ytd-masthead #start,' +
      'ytd-masthead #logo-container {' +
      'display: flex !important; visibility: visible !important; }' +
      '::selection { background: rgba(255, 0, 0, 0.35) !important; }';
    (document.head || document.documentElement).appendChild(s);
  }
  function pasangNav() {
    try {
      if (document.getElementById('ell-bottomnav')) return;
      var nav = document.createElement('div');
      nav.id = 'ell-bottomnav';
      nav.style.cssText =
        'position:fixed;left:0;right:0;bottom:0;z-index:9999;' +
        'display:flex;justify-content:space-around;align-items:center;' +
        'background:rgba(15,15,25,0.88);' +
        'border-top:1px solid rgba(255,255,255,0.08);' +
        'backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);' +
        'padding:6px 0 calc(env(safe-area-inset-bottom) + 6px);' +
        'font-family:Roboto,Arial,sans-serif;';
      var _svg = '<svg width="24" height="24" viewBox="0 0 24 24" ' +
        'fill="none" stroke="#ffffff" stroke-width="1.8" ' +
        'stroke-linecap="round" stroke-linejoin="round">';
      var _iBeranda = _svg +
        '<path d="M3 11.5 12 4l9 7.5"/><path d="M5.5 9.8V20h13V9.8"/>' +
        '<path d="M9.8 20v-4.8h4.4V20"/></svg>';
      var _iShorts =
        '<svg width="24" height="24" viewBox="0 0 24 24" fill="#ffffff">' +
        '<path d="M13 2 4.5 13.5H11L9.5 22 19 10h-6.5z"/></svg>';
      var _iBuat = _svg +
        '<circle cx="12" cy="12" r="8.5"/>' +
        '<path d="M12 8.5v7M8.5 12h7"/></svg>';
      var _iLangganan = _svg +
        '<rect x="3" y="7.5" width="18" height="12" rx="2.5"/>' +
        '<path d="M6.2 7.5 8.4 4.5h7.2l2.2 3"/>' +
        '<polygon points="10.2,10.6 15.8,13.5 10.2,16.4" fill="#ffffff" ' +
        'stroke="none"/></svg>';
      var _iProfil = _svg +
        '<circle cx="12" cy="8" r="3.6"/>' +
        '<path d="M4.8 20.2c1.4-3.4 4-5.1 7.2-5.1s5.8 1.7 7.2 5.1"/></svg>';
      var items = [
        [_iBeranda, 'Beranda', 'https://www.youtube.com/'],
        [_iShorts, 'Shorts', 'https://www.youtube.com/shorts'],
        [_iBuat, 'Buat', 'https://www.youtube.com/upload'],
        [_iLangganan, 'Langganan',
            'https://www.youtube.com/feed/subscriptions'],
        [_iProfil, 'Profil', 'https://www.youtube.com/account']
      ];
      for (var i = 0; i < items.length; i++) {
        (function (it) {
          var b = document.createElement('div');
          b.style.cssText =
            'display:flex;flex-direction:column;align-items:center;' +
            'color:#ffffff;cursor:pointer;min-width:56px;';
          b.innerHTML =
            '<div style="line-height:0">' + it[0] +
            '</div>' + '<div style="font-size:10px;margin-top:3px">' +
            it[1] + '</div>';
          b.onclick = function () { window.location.href = it[2]; };
          nav.appendChild(b);
        })(items[i]);
      }
      (document.body || document.documentElement).appendChild(nav);
    } catch (e) {}
  }
  pasangDark();
  pasangNav();
  if (!window.__ellTemaDesktopObs) {
    window.__ellTemaDesktopObs = true;
    var t = null;
    var obs = new MutationObserver(function () {
      if (t) clearTimeout(t);
      t = setTimeout(function () { pasangDark(); pasangNav(); }, 250);
    });
    try {
      obs.observe(document.head || document.documentElement,
          { childList: true });
    } catch (e) {}
  }
})();
''';

/// Sembunyikan animasi lompatan bawaan halaman YouTube asli (mode
/// native): lompatan kini digambar overlay aplikasi sendiri
/// (_LompatAnimasi) jadi tidak tampil ganda.
const _jsSembunyiAnimasiYt = r'''
(function () {
  var styleId = 'ell-sembunyi-animasi-yt';
  if (document.getElementById(styleId)) return;
  var s = document.createElement('style');
  s.id = styleId;
  s.textContent =
    '[class*="doubletap"] { display: none !important; }' +
    '.ytp-doubletap-ui-legacy { display: none !important; }';
  (document.head || document.documentElement).appendChild(s);
})();
''';

/// Jembatan adopsi WebView jelajah -> ruang (alur Rave): controller WebView
/// halaman platform dipakai ulang di ruang tanpa muat ulang halaman.
/// Laporan SyncBridge diteruskan ke handler ruang lewat _penerusSinkronWeb.
void Function(String)? _penerusSinkronWeb;
WebViewController? _webDariJelajah;
String _urlWebDariJelajah = '';

/// Bersihkan judul halaman YouTube asli dari akhiran " - YouTube".
String _judulBersihYt(String mentah) {
  var j = mentah.trim();
  const suf = ' - YouTube';
  if (j.endsWith(suf)) j = j.substring(0, j.length - suf.length).trim();
  return j;
}

/// ID platform dari sebuah URL (host dicocokkan ke daftar platform).
String _idDariUrl(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return 'web';
  final h = u.host.toLowerCase();
  bool cocok(String d) => h == d || h.endsWith('.$d');
  if (cocok('youtube.com')) return 'youtube';
  if (cocok('netflix.com')) return 'netflix';
  if (cocok('primevideo.com')) return 'prime';
  if (cocok('disneyplus.com') || cocok('hotstar.com')) return 'disney';
  if (cocok('max.com')) return 'hbomax';
  if (cocok('crunchyroll.com')) return 'crunchyroll';
  if (cocok('tubitv.com')) return 'tubi';
  if (cocok('twitch.tv')) return 'twitch';
  if (cocok('soundcloud.com')) return 'soundcloud';
  if (cocok('x.com') || cocok('twitter.com')) return 'x';
  if (h == 'drive.google.com') return 'drive';
  if (h == 'photos.google.com') return 'photos';
  return 'web';
}

String _namaDariId(String id) {
  for (final p in _semuaPlatform) {
    if (p.id == id) return p.nama;
  }
  return 'Web';
}

/// roomId nobar bersama: dari nama berdua (sinkron tab Profil). Selalu sama
/// di kedua akun supaya langsung terhubung tanpa kode undangan manual.
String _roomIdDari(String a, String p) {
  final aa = a.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final pp = p.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return '${aa.isEmpty ? 'ell' : aa}-${pp.isEmpty ? 'ubill' : pp}-berdua';
}

/// Tebakan halaman konten per platform dari URL-nya. Untuk WEB bebas,
/// deteksi diserahkan ke ada/tidaknya elemen <video> dari JS.
bool _miripHalamanKonten(String url, _Platform p) {
  final u = Uri.tryParse(url);
  if (u == null || u.host.isEmpty) return false;
  final h = u.host.toLowerCase();
  final path = u.path.toLowerCase();
  bool cocok(String d) => h == d || h.endsWith('.$d');
  switch (p.id) {
    case 'youtube':
      return cocok('youtube.com') &&
          (path.startsWith('/watch') ||
              path.startsWith('/shorts/') ||
              path.startsWith('/live/'));
    case 'netflix':
      return cocok('netflix.com') && path.contains('/watch/');
    case 'prime':
      return cocok('primevideo.com') &&
          (path.contains('/detail/') ||
              path.contains('/gp/video/detail') ||
              path.contains('/watch'));
    case 'disney':
      return (cocok('disneyplus.com') || cocok('hotstar.com')) &&
          (path.startsWith('/video/') ||
              path.contains('/play/') ||
              path.contains('/watch'));
    case 'hbomax':
      return cocok('max.com') &&
          (path.contains('/watch/') ||
              path.contains('/movies/') ||
              path.contains('/shows/'));
    case 'crunchyroll':
      return cocok('crunchyroll.com') && path.contains('/watch/');
    case 'tubi':
      return cocok('tubitv.com') &&
          (path.contains('/movies/') ||
              path.contains('/series/') ||
              path.contains('/watch/'));
    case 'twitch':
      {
        if (!cocok('twitch.tv')) return false;
        final seg = path.split('/').where((s) => s.isNotEmpty).toList();
        if (seg.length != 1) return false;
        return !{
          'directory',
          'following',
          'login',
          'signup',
          'search',
          'settings',
          'dashboard',
          'videos',
          'clips',
          'p',
        }.contains(seg[0]);
      }
    case 'soundcloud':
      return cocok('soundcloud.com') &&
          path.split('/').where((s) => s.isNotEmpty).length >= 2;
    case 'x':
      return cocok('x.com') && RegExp(r'^/[^/]+/status/\d+').hasMatch(path);
    case 'drive':
      return h == 'drive.google.com' &&
          (path.contains('/file/d/') || path.contains('open'));
    case 'photos':
      return h == 'photos.google.com' && path.startsWith('/photo/');
  }
  return false;
}

const _uDune =
    'https://lh3.googleusercontent.com/aida/ALJJyrBVq5HxWVgt2mg_nA93onwMceN26JCRWyMFqHfJLIZEJzgb4Sa2tD7GHRBw_Z6azOQDTeCJtjg5S14J7CLT_tmY4UIgX4uo-yf3dbqb3ivJaVJDy5zo3eE0sVL2SFISwdG5XDosNkJga3Getc9xOb1gmjLXFeNA1vgdFm86tcCGD9bvSORMLp77eAZH52fV9w_mO2XPU04811aQOJGRm8Gh3jzFWtd0K62ZoeYbUy8R1c2eUt4';
const _uLofi =
    'https://lh3.googleusercontent.com/aida/ALJJyrCbG_I4KZItw2ML3DCP-OLeiuywL6TkpwLt_i7KHBYMT9QpPHOxIMFPQT7TKkFpuicNkSGPQSiNn8RE9SuVH0gSkyFxP7jFvt-rMPDmdq6acoKG6NJcnLcNXmj5b4QQHjFvjHVg3hsPEVJBzcKaRfWG09qAafVKQYdU2jgAYyzIhY0puo_dDQ85GDnHT6hjGJlz56XAPcEMLz8MeT4V70leUSuOL6TexjPhBz42RPtzICSBvA';
const _uSummer =
    'https://lh3.googleusercontent.com/aida/ALJJyrBAeqFVwyAMZSpexFhdcMC3-ulYmdFo0eI5WJMNDlmHg_cN9HuA8nWTeFBW0MzebSyVdEPNYwfHLoV1l_27YRit9sZcWSbnwD-BjmNG8aiJDDFeItI5n_Qt1D77ha3qzI4FYDj9HTfB66Qk3HMb8uUrxhcfrlYPUd6RZGGJqU0KeH6HEEy6lkAKQ-kCb1W14Jzc-cvn-GSjv7LKlXZ7JOICRB11c7nO1YbUWjAZGhNEiara9HRf5F-auAC4IYU';

const _sampelDune = _Video(
    id: 'dune',
    judul: 'Dune: Part Two',
    platform: 'Netflix',
    thumb: _uDune,
    durasi: '2:46:00');
const _sampelLofi = _Video(
    id: 'lofi',
    judul: 'Tokyo Rainy Cafe Lo-Fi Beats',
    platform: 'YouTube',
    thumb: _uLofi,
    durasi: '38:57');
const _sampelSummer = _Video(
    id: 'summer',
    judul: 'Summer Meadow Anime Ambience',
    platform: 'YouTube',
    thumb: _uSummer,
    durasi: '22:05');

Widget _logoPlatform(_Platform p) {
  Text teks(String s, double ukuran,
          {FontWeight berat = FontWeight.w700,
          bool miring = false,
          double renggang = 0}) =>
      Text(s,
          style: TextStyle(
              color: Colors.white,
              fontSize: ukuran,
              fontWeight: berat,
              fontStyle: miring ? FontStyle.italic : FontStyle.normal,
              letterSpacing: renggang));
  switch (p.id) {
    case 'youtube':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        teks('You', 27),
        const SizedBox(width: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 1.5),
              borderRadius: BorderRadius.circular(8)),
          child: const Text('Tube',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w700)),
        ),
      ]);
    case 'x':
      return const Text('𝕏',
          style: TextStyle(
              color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800));
    case 'soundcloud':
      return Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.graphic_eq, color: Colors.white, size: 26),
        teks('SOUNDCLOUD', 15, berat: FontWeight.w600, renggang: -0.5),
      ]);
    case 'netflix':
      return teks('NETFLIX', 30, renggang: 1);
    case 'prime':
      return Column(mainAxisSize: MainAxisSize.min, children: [
        teks('prime', 27),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 62,
              height: 2,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999))),
          const Icon(Icons.arrow_right_alt_rounded,
              color: Colors.white, size: 16),
        ]),
      ]);
    case 'disney':
      return teks('Disney+', 27, miring: true);
    case 'hbomax':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        teks('HBO', 29, berat: FontWeight.w900, renggang: -1),
        teks('max', 27, berat: FontWeight.w400),
      ]);
    case 'crunchyroll':
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: const Center(
            child: SizedBox(
              width: 11,
              height: 11,
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle)),
            ),
          ),
        ),
        const SizedBox(height: 2),
        teks('Crunchyroll', 17, berat: FontWeight.w500),
      ]);
    case 'tubi':
      return teks('tubi', 32, berat: FontWeight.w800, renggang: -1);
    case 'twitch':
      return teks('twitch', 28, berat: FontWeight.w800, renggang: -1);
    case 'playlist':
      return teks('Playlist', 26, miring: true, berat: FontWeight.w600);
    case 'drive':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.change_history, color: Colors.white, size: 30),
        const SizedBox(width: 8),
        teks('Drive', 26, berat: FontWeight.w400),
      ]);
    case 'photos':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.auto_awesome_mosaic,
            color: Colors.white, size: 30),
        const SizedBox(width: 8),
        teks('Photos', 26, berat: FontWeight.w400),
      ]);
    case 'web':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.language, color: Colors.white, size: 32),
        const SizedBox(width: 8),
        teks('WEB', 23, renggang: 2),
      ]);
    case 'mixdj':
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          teks('rave', 31, berat: FontWeight.w800, renggang: -1),
          const SizedBox(width: 3),
          teks('DJ', 14, berat: FontWeight.w700),
        ],
      );
    case 'karaoke':
      return teks('Karaoke', 27, miring: true);
    case 'live':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: const BoxDecoration(
              color: _danger, shape: BoxShape.circle),
        ),
        const SizedBox(width: 9),
        teks('LIVE', 23, renggang: 2),
      ]);
    case 'likes':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.favorite_border, color: Colors.white, size: 29),
        const SizedBox(width: 3),
        teks('Likes', 26, berat: FontWeight.w400),
      ]);
    case 'history':
      return Row(mainAxisSize: MainAxisSize.min, children: [
        teks('Hist', 26, berat: FontWeight.w400),
        const Icon(Icons.history, color: Colors.white, size: 24),
        teks('ry', 26, berat: FontWeight.w400),
      ]);
    default:
      return teks(p.nama, 18);
  }
}

class PemilihPlatformPage extends StatefulWidget {
  /// True kalau dibuka dari Ruang Nonton: pilihan dikembalikan ke Ruang,
  /// bukan membuka Ruang baru.
  final bool dariRuang;
  const PemilihPlatformPage({super.key, this.dariRuang = false});

  @override
  State<PemilihPlatformPage> createState() => _PemilihPlatformState();
}

class _PemilihPlatformState extends State<PemilihPlatformPage> {
  String cari = '';
  bool memuat = false;
  String _heroDitekan = '';
  bool rayAktif = true;
  _Video? terakhir;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final prefs = await SharedPreferences.getInstance();
    _Video? v;
    try {
      final raw = prefs.getString('ntn_videoTerakhir');
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map) {
          v = _Video.dariJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      rayAktif = _bacaSetelan(prefs)['backgroundTheme'] != 'Gelap Pekat';
      terakhir = v;
    });
  }

  Future<void> _pilih(_Platform p) async {
    setState(() => memuat = true);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    final hasil = await Navigator.push<_Video>(
      context,
      MaterialPageRoute(
        builder: (_) => p.id == 'youtube'
            ? _GotubePage(dariRuang: widget.dariRuang)
            : _PlatformPage(
                platform: p,
                dariRuang: widget.dariRuang,
                rayAktif: rayAktif),
      ),
    );
    if (!mounted) return;
    setState(() => memuat = false);
    if (hasil != null && widget.dariRuang) Navigator.pop(context, hasil);
  }

  void _lanjut() {
    if (widget.dariRuang) {
      if (terakhir == null) {
        _toastDi(context, 'Belum ada video dipilih');
        return;
      }
      Navigator.pop(context, terakhir);
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
          builder: (_) =>
              RuangNontonPage(video: terakhir)),
      (r) => r.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pYt = _semuaPlatform.firstWhere((p) => p.id == 'youtube');
    final pNf = _semuaPlatform.firstWhere((p) => p.id == 'netflix');

    // Tile grid sumber yang benar-benar jalan (YouTube & Netflix saja),
    // animasi scale halus saat ditekan.
    Widget logoSentuh(_Platform p) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _heroDitekan = p.id),
          onTapUp: (_) => setState(() => _heroDitekan = ''),
          onTapCancel: () => setState(() => _heroDitekan = ''),
          child: InkWell(
            onTap: () => _pilih(p),
            borderRadius: BorderRadius.circular(16),
            child: Center(
              child: AnimatedScale(
                scale: _heroDitekan == p.id ? 1.35 * 0.94 : 1.35,
                duration: const Duration(milliseconds: 140),
                child: _logoPlatform(p),
              ),
            ),
          ),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          const Positioned.fill(child: _RaveMeshBackground()),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.search,
                        color: Colors.white70, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        style: const TextStyle(color: Colors.white),
                        cursorColor: Colors.white,
                        decoration: const InputDecoration(
                          hintText: 'Cari',
                          hintStyle: TextStyle(color: Colors.white70),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (v) =>
                            setState(() => cari = v.trim().toLowerCase()),
                      ),
                    ),
                  ]),
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 2.2,
                        children: [
                          if (cari.isEmpty ||
                              pYt.nama.toLowerCase().contains(cari))
                            logoSentuh(pYt),
                          if (cari.isEmpty ||
                              pNf.nama.toLowerCase().contains(cari))
                            logoSentuh(pNf),
                        ],
                      ),
                      if (!cari.isEmpty &&
                          !pYt.nama.toLowerCase().contains(cari) &&
                          !pNf.nama.toLowerCase().contains(cari))
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text('Tidak ada platform cocok',
                              style: TextStyle(color: Colors.white70)),
                        ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          if (memuat)
            const Positioned.fill(
              child: Center(child: _LoaderNadi()),
            ),
        ]),
      ),
    );
  }
}

/// Halaman satu platform, meniru bilah atas & isi "layanan web" di desain.
/// Memilih video mengembalikan _Video (dan membuka Ruang Nonton kalau
/// dibuka dari Beranda).
class _PlatformPage extends StatefulWidget {
  final _Platform platform;
  final bool dariRuang;
  final bool rayAktif;
  const _PlatformPage(
      {required this.platform, required this.dariRuang, required this.rayAktif});

  @override
  State<_PlatformPage> createState() => _PlatformPageState();
}

class _PlatformPageState extends State<_PlatformPage> {
  final _linkCtrl = TextEditingController();
  final _judulCtrl = TextEditingController();
  final _emailCtrl = TextEditingController(text: 'ell.ubill@gmail.com');
  String _thumbLatar = '';
  bool menyimpan = false;

  @override
  void initState() {
    super.initState();
    _muatLatar();
  }

  Future<void> _muatLatar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mentah = prefs.getString('ntn_videoTerakhir');
      if (mentah == null || !mounted) return;
      final v = _Video.dariJson(
          Map<String, dynamic>.from(jsonDecode(mentah) as Map));
      setState(() => _thumbLatar = _thumbUntuk(v.link, v.thumb));
    } catch (_) {}
  }

  @override
  void dispose() {
    _linkCtrl.dispose();
    _judulCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _bukaVideo(_Video v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_videoTerakhir', jsonEncode(v.keJson()));
    if (!mounted) return;
    if (widget.dariRuang) {
      Navigator.pop(context, v);
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
            builder: (_) =>
                RuangNontonPage(video: v)),
        (r) => r.isFirst,
      );
    }
  }

  Future<void> _simpanLink() async {
    var teks = _linkCtrl.text.trim();
    if (teks.isEmpty) {
      _toastDi(context, 'Tempel link dulu');
      return;
    }
    if (!teks.startsWith('http')) teks = 'https://$teks';
    final u = Uri.tryParse(teks);
    if (u == null || !u.host.contains('.')) {
      _toastDi(context, 'Link belum benar');
      return;
    }
    setState(() => menyimpan = true);
    final galat = await _simpanKeRiwayat(teks, _judulCtrl.text);
    if (!mounted) return;
    setState(() => menyimpan = false);
    if (galat != null) {
      _toastDi(context, galat);
      return;
    }
    await _bukaVideo(_Video(
      judul: _judulCtrl.text.trim().isEmpty ? u.host : _judulCtrl.text.trim(),
      platform: _sumberDariUri(u),
      link: teks,
      thumb: _thumbUntuk(teks, ''),
    ));
  }

  Widget _kartuTambah() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _outlineVar),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tambah Tontonan Kalian', style: _gaya(15, FontWeight.w700)),
          Text('Tempel link dari ${widget.platform.nama}, simpan ke riwayat berdua.',
              style: _gaya(12, FontWeight.w400, _variant)),
          const SizedBox(height: 8),
          TextField(
            controller: _linkCtrl,
            style: _gaya(15, FontWeight.w400),
            cursorColor: Colors.white,
            keyboardType: TextInputType.url,
            decoration: _dekor('Tempel link'),
          ),
          TextField(
            controller: _judulCtrl,
            style: _gaya(15, FontWeight.w400),
            cursorColor: Colors.white,
            decoration: _dekor('Judul (boleh kosong)'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.white, foregroundColor: _surface),
              onPressed: menyimpan ? null : _simpanLink,
              child: Text(menyimpan ? 'Menyimpan...' : 'Simpan & Tonton'),
            ),
          ),
        ]),
      );

  Widget _kartuBesar(_Video v, String label) => Material(
        color: _panel,
        shape: _bentuk(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _bukaVideo(v),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 176, child: _gambarVideo(v, ukuranIkon: 44)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.judul,
                        style: _gaya(15, FontWeight.w700),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(label, style: _gaya(12, FontWeight.w400, _variant)),
                  ]),
            ),
          ]),
        ),
      );

  Widget _kartuBaris(_Video v) => Material(
        color: _panel,
        shape: _bentuk(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _bukaVideo(v),
          child: Row(children: [
            SizedBox(
              width: 112,
              height: 64,
              child: _gambarVideo(v, ukuranIkon: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.judul,
                        style: _gaya(14, FontWeight.w700),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      v.durasi.isEmpty
                          ? v.platform
                          : '${v.platform} • ${v.durasi}',
                      style: _gaya(12, FontWeight.w400, _variant),
                    ),
                  ]),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.play_arrow_rounded, color: _variant),
            ),
          ]),
        ),
      );

  Widget _tabYouTube() => Container(
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(top: BorderSide(color: _outlineVar)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _TabYT(Icons.home_rounded, 'Beranda', Colors.white),
              _TabYT(Icons.bolt_outlined, 'Shorts', _variant),
              _TabYT(Icons.person_outline_rounded, 'Anda', _variant),
            ]),
      );

  Widget _isi() {
    final id = widget.platform.id;
    if (widget.platform.urlAwal.isNotEmpty) {
      return HalamanPlatformWeb(
        platform: widget.platform,
        tertanam: true,
        dariRuang: widget.dariRuang,
      );
    }
    if (id == 'netflix') {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          const Text('NETFLIX',
              style: TextStyle(
                  color: _danger,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2)),
          const SizedBox(height: 16),
          Text('Masuk', style: _gaya(20, FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            style: _gaya(14, FontWeight.w400),
            cursorColor: Colors.white,
            decoration: InputDecoration(
              hintText: 'Email atau nomor ponsel',
              hintStyle: _gaya(14, FontWeight.w400, _variant),
              filled: true,
              fillColor: _containerHigh,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _outlineVar),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => _bukaVideo(_sampelDune),
            child: const Text('Lanjutkan'),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _toastDi(context, 'Membuka Bantuan'),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Dapatkan Bantuan',
                    style: _gaya(14, FontWeight.w400, _variant)),
                Icon(Icons.expand_more, color: _variant, size: 18),
              ]),
            ),
          ),
          Text(
            'Halaman ini dilindungi oleh reCAPTCHA Google untuk memastikan kamu bukan bot.',
            style: _gaya(12, FontWeight.w400, _variant),
          ),
          const SizedBox(height: 16),
          _kartuBaris(_sampelDune),
          const SizedBox(height: 16),
          _kartuTambah(),
        ],
      );
    }
    if (id == 'youtube') {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _kartuTambah(),
          const SizedBox(height: 20),
          _kartuBesar(_sampelLofi, 'Lofi Girl • ${_sampelLofi.durasi}'),
          const SizedBox(height: 20),
          _kartuBesar(_sampelSummer, 'Ghibli Chill • ${_sampelSummer.durasi}'),
        ],
      );
    }
    if (id == 'prime') {
      const a = _Video(
          id: 'prime1',
          judul: 'Across the Neon Skyline',
          platform: 'Prime Video',
          thumb: _uDune);
      const b = _Video(
          id: 'prime2',
          judul: 'Midnight Stadium Encore Live',
          platform: 'Prime Video',
          thumb: _uLofi);
      const c = _Video(
          id: 'prime3',
          judul: 'Dune: Part Two',
          platform: 'Prime Video',
          thumb: _uDune,
          durasi: '2:46:00');
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _kartuTambah(),
          const SizedBox(height: 16),
          _kartuBaris(a),
          const SizedBox(height: 12),
          _kartuBaris(b),
          const SizedBox(height: 12),
          _kartuBaris(c),
        ],
      );
    }
    final nama = widget.platform.nama;
    final daftar = [
      _Video(
          id: 'gen1',
          judul: 'Momen Jalan Sore Berdua',
          platform: nama,
          thumb: _uSummer),
      _Video(
          id: 'gen2',
          judul: 'Klip Liburan Ell & Ubill',
          platform: nama,
          thumb: _uLofi),
      _Video(
          id: 'gen3',
          judul: 'Tokyo Rainy Cafe Lo-Fi Beats',
          platform: nama,
          thumb: _uLofi,
          durasi: '38:57'),
      _Video(
          id: 'gen4',
          judul: 'Across the Neon Skyline',
          platform: nama,
          thumb: _uDune),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kartuTambah(),
        const SizedBox(height: 16),
        for (var i = 0; i < daftar.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _kartuBaris(daftar[i]),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.platform;
    final youtube = p.id == 'youtube';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(children: [
          Positioned.fill(
              child: _LatarBlurVideo(
                  thumbUrl: _thumbLatar.isEmpty ? null : _thumbLatar)),
          SafeArea(
            child: Column(children: [
              // Bilah atas layanan (hanya halaman bawaan; halaman web
              // tampil penuh seperti di Rave, tombol kembali melayang)
              if (widget.platform.urlAwal.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: const BoxDecoration(
                  color: _panel,
                  border: Border(bottom: BorderSide(color: _outlineVar)),
                ),
                child: youtube
                    ? Row(children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.chevron_left_rounded,
                              color: Colors.white, size: 28),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: _danger,
                              borderRadius: BorderRadius.circular(4)),
                          child: const Icon(Icons.play_arrow_rounded,
                              color: Colors.white, size: 14),
                        ),
                        const SizedBox(width: 8),
                        Text('YouTube', style: _gaya(17, FontWeight.w700)),
                        const Spacer(),
                        const Icon(Icons.search, color: Colors.white),
                      ])
                    : Row(children: [
                        Material(
                          color: _containerHigh,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.pop(context),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(Icons.chevron_left_rounded,
                                  color: Colors.white, size: 26),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(children: [
                            Text(p.nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _gaya(15, FontWeight.w700)),
                            Text(p.domain,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _gaya(12, FontWeight.w400, _variant)),
                          ]),
                        ),
                        if (p.urlAwal.isEmpty)
                        Material(
                          color: _containerHigh,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _bukaVideo(
                              p.id == 'netflix'
                                  ? _sampelDune
                                  : _Video(
                                      judul: 'Belum ada video dipilih',
                                      platform: p.nama),
                            ),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(Icons.chevron_right_rounded,
                                  color: Colors.white, size: 26),
                            ),
                          ),
                        ),
                      ]),
              ),
              Expanded(child: _isi()),
              if (youtube && widget.platform.urlAwal.isEmpty) _tabYouTube(),
            ]),
          ),
        ]),
      ),
    );
  }
}


/// Halaman web internal satu platform (YouTube, Netflix, dst): user bisa
/// login akun masing-masing, browse, dan search seperti di browser biasa,
/// tanpa pindah ke aplikasi lain. Tombol "Tonton Bareng" muncul otomatis
/// begitu halaman konten terdeteksi.
/// Jelajah YouTube gaya GoTube: cari + daftar video dari
/// server sendiri, ketuk langsung masuk ruang. Situs YouTube
/// resmi tetap dibuka dari ikon bahasa di kepala.
class _GotubePage extends StatefulWidget {
  final bool dariRuang;
  const _GotubePage({super.key, this.dariRuang = false});

  @override
  State<_GotubePage> createState() => _GotubePageState();
}

class _GotubePageState extends State<_GotubePage> {
  final _cariCtrl = TextEditingController();
  List<Map<String, dynamic>> _hasil = [];
  bool _muat = false;
  String _galat = '';
  String _katAktif = 'featured';

  @override
  void initState() {
    super.initState();
    _cari('', 'featured');
  }

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  Future<void> _cari(String q, [String kat = 'featured']) async {
    if (_muat) return;
    final kataAwal = q.trim();
    if (mounted) {
      setState(() {
        _muat = true;
        _galat = '';
        _katAktif = kataAwal.isEmpty ? kat : 'cari';
      });
    }
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final prefs = await SharedPreferences.getInstance();
      var base = (prefs.getString('ntn_serverUrl') ?? '').trim();
      if (base.isEmpty) base = _serverUrlBawaan;
      base = base.replaceAll(RegExp(r'/+$'), '');
      final tokenMentah =
          (prefs.getString('ntn_serverToken') ?? '').trim();
      final token =
          tokenMentah.isNotEmpty ? tokenMentah : _serverTokenBawaan;
      final kata = q.trim();
      final alamat = kata.isEmpty
          ? (_katAktif == 'featured'
              ? '$base/api/feed'
              : '$base/api/feed?cat=$_katAktif')
          : '$base/api/feed?q=${Uri.encodeQueryComponent(kata)}';
      final req = await client
          .getUrl(Uri.parse(alamat))
          .timeout(const Duration(seconds: 30));
      req.headers.set('X-Ell-Token', token);
      final resp =
          await req.close().timeout(const Duration(seconds: 90));
      final body = await resp
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 90));
      if (resp.statusCode != 200) {
        if (mounted) {
          setState(() => _galat = 'Server daftar video belum bisa dihubungi.');
        }
        return;
      }
      final j = Map<String, dynamic>.from(jsonDecode(body) as Map);
      final vids = (j['videos'] as List?) ?? [];
      final hasil = vids
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      if (!mounted) return;
      setState(() => _hasil = hasil);
    } catch (_) {
      if (mounted) {
        setState(() => _galat = 'Server daftar video belum bisa dihubungi.');
      }
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _muat = false);
    }
  }

  String _formatViews(Object? v) {
    final num n = v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);
    String ringkas(double x) =>
        x.toStringAsFixed(1).replaceAll('.', ',');
    if (n >= 1000000) return '${ringkas(n / 1000000)} jt';
    if (n >= 1000) return '${ringkas(n / 1000)} rb';
    return '${n.toInt()}';
  }

  void _buka(Map<String, dynamic> v) {
    final id = (v['id'] ?? '').toString();
    if (id.isEmpty) return;
    final video = _Video(
      id: id,
      judul: (v['title'] ?? 'Tanpa judul').toString(),
      platform: 'YouTube',
      link: 'https://www.youtube.com/watch?v=$id',
      thumb: (v['thumb'] ?? '').toString(),
      durasi: (v['durasi'] ?? '').toString(),
    );
    if (widget.dariRuang) {
      Navigator.pop(context, video);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RuangNontonPage(video: video)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          const Positioned.fill(child: _RaveMeshBackground()),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Row(children: [
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                  ),
                  Expanded(
                    child: Text('GoTube',
                        style: _gaya(18, FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Buka situs YouTube',
                    onPressed: () {
                      final yt = _semuaPlatform.firstWhere(
                          (p) => p.id == 'youtube',
                          orElse: () => _semuaPlatform.first);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => _PlatformPage(
                                platform: yt,
                                dariRuang: widget.dariRuang,
                                rayAktif: true)),
                      );
                    },
                    icon: const Icon(Icons.language_rounded,
                        color: Colors.white70),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.search,
                        color: Colors.white70, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _cariCtrl,
                        style: const TextStyle(color: Colors.white),
                        cursorColor: Colors.white,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _cari,
                        decoration: const InputDecoration(
                          hintText: 'Cari video',
                          hintStyle: TextStyle(color: Colors.white70),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cari',
                      onPressed: () => _cari(_cariCtrl.text),
                      icon: const Icon(Icons.search_rounded,
                          color: Colors.white),
                    ),
                  ]),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final c in const [
                      ('featured', 'Unggulan'),
                      ('popular', 'Populer'),
                      ('music', 'Musik'),
                      ('gaming', 'Gaming'),
                      ('movies', 'Film'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () {
                            _cariCtrl.clear();
                            _cari('', c.$1);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: _katAktif == c.$1
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: Colors.white
                                      .withValues(alpha: 0.12)),
                            ),
                            child: Text(c.$2,
                                style: TextStyle(
                                    color: _katAktif == c.$1
                                        ? Colors.black
                                        : Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _muat && _hasil.isEmpty
                    ? const Center(child: _LoaderNadi(ukuran: 48))
                    : _hasil.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.cloud_off_rounded,
                                        color: Colors.white70, size: 32),
                                    const SizedBox(height: 10),
                                    Text(
                                      _galat.isEmpty
                                          ? 'Belum ada hasil. Ketik kata kunci lalu cari.'
                                          : _galat,
                                      textAlign: TextAlign.center,
                                      style:
                                          _gaya(13, FontWeight.w400, _variant),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton(
                                      onPressed: () => _cari(_cariCtrl.text),
                                      child: const Text('Coba Lagi'),
                                    ),
                                  ]),
                            ),
                          )
                        : ListView.builder(
                            padding:
                                const EdgeInsets.fromLTRB(12, 4, 12, 20),
                            itemCount: _hasil.length,
                            itemBuilder: (_, i) {
                              final v = _hasil[i];
                              final judul =
                                  (v['title'] ?? 'Tanpa judul').toString();
                              final channel =
                                  (v['channel'] ?? '').toString();
                              final views =
                                  num.tryParse('${v['views'] ?? 0}') ?? 0;
                              final durasi =
                                  (v['durasi'] ?? '').toString();
                              final sub = [
                                if (channel.isNotEmpty) channel,
                                if (views > 0)
                                  '${_formatViews(views)} ditonton',
                                if (durasi.isNotEmpty) durasi,
                              ].join(' \u2022 ');
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: Colors.white
                                          .withValues(alpha: 0.08)),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => _buka(v),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: SizedBox(
                                              width: 120,
                                              height: 68,
                                              child: Image.network(
                                                (v['thumb'] ?? '').toString(),
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    Container(
                                                  color: Colors.white10,
                                                  child: const Icon(
                                                      Icons.play_arrow_rounded,
                                                      color: Colors.white70),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(judul,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: _gaya(13,
                                                          FontWeight.w600)),
                                                  const SizedBox(height: 4),
                                                  Text(sub,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: _gaya(
                                                          11,
                                                          FontWeight.w400,
                                                          _variant)),
                                                ]),
                                          ),
                                        ]),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class HalamanPlatformWeb extends StatefulWidget {
  final _Platform platform;

  /// true bila tertanam di dalam _PlatformPage (header sudah ditangani sana).
  final bool tertanam;

  /// true bila dibuka dari Pemilih Platform di dalam Ruang Nonton: hasil
  /// pilihan dikembalikan ke ruang alih-alih membuka ruang baru.
  final bool dariRuang;

  const HalamanPlatformWeb({
    super.key,
    required this.platform,
    this.tertanam = false,
    this.dariRuang = false,
  });

  @override
  State<HalamanPlatformWeb> createState() => _HalamanPlatformWebState();
}

class _HalamanPlatformWebState extends State<HalamanPlatformWeb>
    with WidgetsBindingObserver {
  late final WebViewController _ctrl;
  final _alamatCtrl = TextEditingController();
  int _muat = 0;
  bool _gagalMuat = false;
  String _url = '';
  String _judul = '';
  bool _adaKonten = false;
  String _sudahAutoId = '';
  bool _sedangPindah = false;
  Timer? _muatTimer;
  bool _sedangMuat = true;
  DateTime? _muatMulai;
  Timer? _timerCekKonten;
  String _diagJs = '-';
  String _diagErr = '-';
  String _diagBlokir = '-';
  bool _sudahAutoReload = false;
  bool _sudahDesktop = false;
  bool _sudahTrending = false;
  bool _feedKosongMentok = false;
  List<Map<String, dynamic>> _feedNative = [];
  bool _feedNativeMuat = false;
  bool _feedNativeCoba = false;

  _Platform get _p => widget.platform;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = WebViewController(
      // Izin media terproteksi (DRM Netflix/Disney+/Prime) langsung diberikan
      // supaya video tidak hitam walau sudah login.
      onPermissionRequest: (r) => r.grant(),
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(
          _p.id == 'youtube' ? Colors.transparent : Colors.black)
      ..setUserAgent(_uaUntukPlatform(_p.id))
      ..setNavigationDelegate(NavigationDelegate(
        // Blokir intent://, market://, nflx:// dkk: tidak pernah ada
        // ERR_UNKNOWN_URL_SCHEME, Netflix tetap terbuka di WebView.
        onNavigationRequest: (req) {
          if (_bolehNavigasi(req.url)) return NavigationDecision.navigate;
          _diagBlokir = req.url;
          // intent:// dari banner aplikasi: ambil URL fallback di
          // fragment-nya bila ada. Mencegah saja membuat load utama
          // mati menjadi halaman kosong yang langsung "selesai".
          try {
            final u = Uri.parse(req.url);
            if (u.scheme == 'intent') {
              final frag = u.fragment;
              const kunci = 'browser_fallback_url=';
              final i = frag.indexOf(kunci);
              if (i >= 0) {
                var v = frag.substring(i + kunci.length);
                final semi = v.indexOf(';');
                if (semi >= 0) v = v.substring(0, semi);
                final dec = Uri.decodeComponent(v);
                if (dec.startsWith('http')) {
                  _ctrl.loadRequest(Uri.parse(dec));
                }
              }
            }
          } catch (_) {}
          return NavigationDecision.prevent;
        },
        onProgress: (prog) {
          if (mounted) setState(() => _muat = prog);
        },
        onWebResourceError: (e) {
          _diagErr =
              '${e.errorCode} ${e.description} main=${e.isForMainFrame}';
          if (mounted) setState(() {});
          if (e.isForMainFrame == true && mounted) {
            setState(() => _gagalMuat = true);
          }
        },
        onPageStarted: (u) {
          _url = u;
          _urlWebDariJelajah = u;
          // PENTING: jangan reset timer/persentase di sini. YouTube
          // (SPA) memicu onPageStarted berulang kali (redirect dan
          // navigasi pushState); reset di sini membuat loader
          // "Memuat..." muter selamanya dan tenggat 15 detik tidak
          // pernah tercapai. Jangkar waktu hanya dipasang saat
          // loadRequest baru dimulai (_tandaiMuatBaru). Di sini kita
          // hanya memulai muatan baru bila sebelumnya sudah selesai
          // (mis. tautan diketuk di dalam halaman).
          if (!_sedangMuat) _tandaiMuatBaru();
          _izinkanCookiePihakKetiga(_ctrl);
          if (_p.id == 'youtube' && u.contains('m.youtube.com'))
            _ctrl.runJavaScript(_jsTemaYoutube);
          if (_p.id == 'youtube' && (u.contains('www.youtube.com') || u.contains('charts.youtube.com')))
            _ctrl.runJavaScript(_jsTemaGelapDesktop);
          if (_p.id == 'web') _alamatCtrl.text = u;
          if (mounted) {
            setState(() {
              _adaKonten = _miripHalamanKonten(u, _p);
            });
          }
          _cekAutoConnect(u);
        },
        onPageFinished: (u) async {
          _url = u;
          _urlWebDariJelajah = u;
          _muatTimer?.cancel();
          _sedangMuat = false;
          if (_p.id != 'youtube') {
            _timerCekKonten?.cancel();
          }
          // youtube.com: poller dibiarkan hidup sampai ia sendiri
          // yang berhenti (feed terdeteksi / kosong sudah ditangani
          // sekali di _cekKontenSekali).
          if (mounted) {
            setState(() {
              _muat = 100;
              _gagalMuat = false;
            });
          }
          if (!(_p.id == 'netflix' && u.contains('/login'))) await _ctrl.runJavaScript(_jsSinkron);
          if (_p.id == 'youtube' && u.contains('m.youtube.com'))
            await _ctrl.runJavaScript(_jsTemaYoutube);
          if (_p.id == 'youtube' && (u.contains('www.youtube.com') || u.contains('charts.youtube.com')))
            await _ctrl.runJavaScript(_jsTemaGelapDesktop);
          if (_p.id == 'youtube' && u.contains('m.youtube.com'))
            await _ctrl.runJavaScript(_jsSembunyiIklanFeed);
          _izinkanCookiePihakKetiga(_ctrl);
          _flushCookie();
          try {
            final t = await _ctrl.getTitle();
            if (t != null && t.isNotEmpty && mounted) {
              setState(() => _judul = t);
            }
          } catch (_) {}
        },
        onUrlChange: (chg) {
          final u = chg.url ?? '';
          _url = u;
          _urlWebDariJelajah = u;
          if (_p.id == 'youtube' && (u.contains('www.youtube.com') || u.contains('charts.youtube.com')))
            _ctrl.runJavaScript(_jsTemaGelapDesktop);
          if (_p.id == 'web') _alamatCtrl.text = u;
          if (mounted) {
            setState(() => _adaKonten = _miripHalamanKonten(u, _p));
          }
          _cekAutoConnect(u);
        },
      ))
      ..addJavaScriptChannel('SyncBridge', onMessageReceived: (m) {
        final penerus = _penerusSinkronWeb;
        if (penerus != null) {
          penerus(m.message);
          return;
        }
        try {
          final data =
              Map<String, dynamic>.from(jsonDecode(m.message) as Map);
          final ev = (data['event'] ?? '').toString();
          final media = data['media'] == true;
          final judul = (data['title'] ?? '').toString();
          if (!mounted) return;
          setState(() {
            // Platform yang dikenal: tombol hanya muncul di halaman video
            // menurut URL, tidak di beranda/penjelajahan. WEB bebas memakai
            // deteksi elemen video dari JS.
            if (_p.id == 'web') {
              if (ev == 'init' || ev == 'tick') {
                _adaKonten = media || _miripHalamanKonten(_url, _p);
              } else if (media) {
                _adaKonten = true;
              }
            }
            if (judul.isNotEmpty) _judul = judul;
          });
          final urlTick = (data['url'] ?? '').toString();
          if (urlTick.isNotEmpty) _cekAutoConnect(urlTick);
        } catch (_) {}
      });
    try {
      final plat = _ctrl.platform;
      if (plat is AndroidWebViewController) {
        plat.setMediaPlaybackRequiresUserGesture(false);
        _izinkanCookiePihakKetiga(_ctrl);
      }
    } catch (_) {}
    _url = _p.urlAwal;
    _tandaiMuatBaru();
    // Muat setelah frame pertama: WebView native sudah tercipta,
    // sehingga cookie pihak ketiga bisa diizinkan SEBELUM halaman
    // dan panggilan API feed-nya mulai berjalan.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _izinkanCookiePihakKetiga(_ctrl);
      try {
        final plat = _ctrl.platform;
        if (plat is AndroidWebViewController) {
          plat.setMediaPlaybackRequiresUserGesture(false);
        }
      } catch (_) {}
      var url = _p.urlAwal;
      if (_p.id == 'youtube') {
        try {
          final prefs = await SharedPreferences.getInstance();
          if (prefs.getBool('ntn_ytDesktop') ?? false) {
            _sudahDesktop = true;
            await _ctrl.setUserAgent(_uaDesktop);
            url = 'https://www.youtube.com/';
            _url = url;
          }
        } catch (_) {}
      }
      _ctrl.loadRequest(Uri.parse(url));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _flushCookie();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _muatTimer?.cancel();
    _timerCekKonten?.cancel();
    _alamatCtrl.dispose();
    super.dispose();
  }

  /// Batas waktu muat jelajah: 15 detik sejak loadRequest terakhir
  /// yang dimulai kita sendiri (bukan sejak onPageStarted terakhir,
  /// yang selalu mundur karena SPA). Saat tenggat lewat, periksa
  /// dulu isi halaman lewat JS: dokumen lengkap berarti selesai
  /// (hindari kartu error palsu pada navigasi SPA yang tidak
  /// memicu onPageFinished).
  void _tandaiMuatBaru() {
    _sedangMuat = true;
    _sudahTrending = false;
    _gagalMuat = false;
    _muatMulai = DateTime.now();
    _jadwalkanBatasMuat();
    _mulaiCekKonten();
  }

  void _jadwalkanBatasMuat() {
    _muatTimer?.cancel();
    final mulai = _muatMulai;
    if (mulai == null) return;
    var sisa = 15 - DateTime.now().difference(mulai).inSeconds;
    if (sisa < 0) sisa = 0;
    _muatTimer = Timer(Duration(seconds: sisa), _batasMuatLewat);
  }

  Future<void> _batasMuatLewat() async {
    if (!mounted || !_sedangMuat) return;
    var selesai = _muat >= 100;
    var feedKosong = false;
    if (!selesai) {
      try {
        final jsBatas = _p.id == 'youtube'
            ? "(function(){var l=document.querySelectorAll('ytm-rich-item-renderer, ytm-video-with-context-renderer, ytm-item-section-renderer, ytd-rich-item-renderer, ytd-video-renderer, ytd-grid-video-renderer');var n=0;for(var i=0;i<l.length;i++){if(l[i].offsetHeight>0)n++;}return document.readyState+':'+n+':'+l.length+':'+(document.body?document.body.children.length:0);})()"
            : "document.readyState + ':' + (document.body ? document.body.children.length : 0)";
        final r = await _ctrl
            .runJavaScriptReturningResult(jsBatas)
            .timeout(const Duration(seconds: 3));
        final t = r.toString().replaceAll('"', '');
        final bagian = t.split(':');
        final anak = int.tryParse(bagian.last) ?? 0;
        final lengkap =
            bagian.isNotEmpty && bagian[0] == 'complete' && anak > 3;
        final itemTerlihat =
            bagian.length > 1 ? (int.tryParse(bagian[1]) ?? 0) : 0;
        selesai = lengkap || (_p.id == 'youtube' && itemTerlihat > 0);
        feedKosong = _p.id == 'youtube' &&
            bagian.length > 3 &&
            itemTerlihat == 0 &&
            lengkap;
      } catch (_) {}
    }
    if (!mounted) return;
    if (!selesai && !_sudahAutoReload) {
      // Satu kesempatan muat ulang otomatis: halaman yang nyangkut
      // di skeleton/load-event yang hilang sering sembuh setelah
      // reload (bundle/Worker yang gagal di percobaan pertama).
      _sudahAutoReload = true;
      _tandaiMuatBaru();
      _sudahAutoReload = true;
      _ctrl.reload();
      return;
    }
    _sedangMuat = false;
    if (!feedKosong) {
      _timerCekKonten?.cancel();
    }
    setState(() {
      if (selesai) {
        _muat = 100;
        _gagalMuat = false;
      } else {
        _gagalMuat = true;
      }
    });
  }

  /// Poller isi DOM: progress WebView YouTube bisa nyangkut di
  /// angka tengah (mis. 70%) karena event load tidak pernah datang,
  /// padahal halaman sudah ter-render. Kelengkapan dinilai dari isi
  /// halaman: YouTube = ada kartu video di feed; platform lain =
  /// readyState complete dengan isi body.
  void _mulaiCekKonten() {
    _timerCekKonten?.cancel();
    _timerCekKonten = Timer.periodic(const Duration(seconds: 1), (_) {
      _cekKontenSekali();
    });
  }

  /// Ambil daftar video asli dari server sendiri untuk panel
  /// penyelamat saat WebView signed-out tetap kosong. Sekali
  /// per kemunculan panel; tombol segarkan yang memuat ulang.
  Future<void> _muatFeedNative() async {
    if (_feedNativeCoba) return;
    _feedNativeCoba = true;
    if (mounted) setState(() => _feedNativeMuat = true);
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final prefs = await SharedPreferences.getInstance();
      var base = (prefs.getString('ntn_serverUrl') ?? '').trim();
      if (base.isEmpty) base = _serverUrlBawaan;
      base = base.replaceAll(RegExp(r'/+$'), '');
      final tokenMentah =
          (prefs.getString('ntn_serverToken') ?? '').trim();
      final token =
          tokenMentah.isNotEmpty ? tokenMentah : _serverTokenBawaan;
      final req = await client
          .getUrl(Uri.parse('$base/api/feed'))
          .timeout(const Duration(seconds: 30));
      req.headers.set('X-Ell-Token', token);
      final resp =
          await req.close().timeout(const Duration(seconds: 90));
      final body = await resp
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 90));
      if (resp.statusCode != 200) return;
      final j = Map<String, dynamic>.from(jsonDecode(body) as Map);
      final vids = (j['videos'] as List?) ?? [];
      final hasil = vids
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      if (!mounted) return;
      setState(() => _feedNative = hasil);
    } catch (_) {
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _feedNativeMuat = false);
    }
  }

  String _formatViews(Object? v) {
    final num n = v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);
    String ringkas(double x) =>
        x.toStringAsFixed(1).replaceAll('.', ',');
    if (n >= 1000000) return '${ringkas(n / 1000000)} jt';
    if (n >= 1000) return '${ringkas(n / 1000)} rb';
    return '${n.toInt()}';
  }

  void _bukaFeedNative(Map<String, dynamic> v) {
    final id = (v['id'] ?? '').toString();
    if (id.isEmpty) return;
    setState(() => _feedKosongMentok = false);
    _tandaiMuatBaru();
    final www = _url.contains('www.youtube.com') || _sudahDesktop;
    _ctrl.loadRequest(Uri.parse(
        www
            ? 'https://www.youtube.com/watch?v=$id'
            : 'https://m.youtube.com/watch?v=$id',
    ));
  }

  /// Panel penyelamat: daftar video asli dari server. Muncul
  /// hanya setelah semua penyelamatan WebView habis dan tetap
  /// kosong, menutup halaman kosong di belakangnya.
  Widget _panelFeedNative() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xE60A0A12),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 2),
              child: Row(children: [
                const Icon(Icons.local_fire_department_rounded,
                    color: _rose, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Sedang Trending',
                      style: _gaya(16, FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Segarkan daftar',
                  onPressed: () {
                    _feedNativeCoba = false;
                    _muatFeedNative();
                  },
                  icon: const Icon(Icons.refresh_rounded,
                      color: Colors.white70),
                ),
                IconButton(
                  tooltip: 'Masuk YouTube',
                  onPressed: () {
                    setState(() => _feedKosongMentok = false);
                    _tandaiMuatBaru();
                    _ctrl.loadRequest(Uri.parse(
                        'https://www.youtube.com/account'));
                  },
                  icon: const Icon(Icons.login_rounded,
                      color: Colors.white70),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () =>
                      setState(() => _feedKosongMentok = false),
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white70),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Beranda YouTube kosong untuk pengguna baru yang belum masuk. Pilih video di bawah ini:',
                  style: _gaya(12, FontWeight.w400, _variant),
                ),
              ),
            ),
            Expanded(
              child: _feedNativeMuat && _feedNative.isEmpty
                  ? const Center(child: _LoaderNadi(ukuran: 48))
                  : _feedNative.isEmpty
                      ? Center(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_rounded,
                                    color: Colors.white70, size: 30),
                                const SizedBox(height: 10),
                                Text('Daftar video belum tersedia',
                                    style: _gaya(14, FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text(
                                    'Server feed sedang tidak bisa dihubungi.',
                                    style:
                                        _gaya(12, FontWeight.w400, _variant)),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: () {
                                    _feedNativeCoba = false;
                                    _muatFeedNative();
                                  },
                                  child: const Text('Coba Lagi'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(
                                        () => _feedKosongMentok = false);
                                    _tandaiMuatBaru();
                                    _ctrl.reload();
                                  },
                                  child: const Text('Muat ulang halaman'),
                                ),
                              ]),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          itemCount: _feedNative.length,
                          itemBuilder: (_, i) {
                            final v = _feedNative[i];
                            final judul =
                                (v['title'] ?? 'Tanpa judul').toString();
                            final channel =
                                (v['channel'] ?? '').toString();
                            final views =
                                num.tryParse('${v['views'] ?? 0}') ?? 0;
                            final durasi =
                                (v['durasi'] ?? '').toString();
                            final sub = [
                              if (channel.isNotEmpty) channel,
                              if (views > 0)
                                '${_formatViews(views)} ditonton',
                              if (durasi.isNotEmpty) durasi,
                            ].join(' \u2022 ');
                            return Container(
                              margin:
                                  const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.white
                                    .withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: Colors.white
                                        .withValues(alpha: 0.08)),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _bukaFeedNative(v),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: SizedBox(
                                            width: 120,
                                            height: 68,
                                            child: Image.network(
                                              (v['thumb'] ?? '').toString(),
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Container(
                                                color: Colors.white10,
                                                child: const Icon(
                                                    Icons.play_arrow_rounded,
                                                    color: Colors.white70),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(judul,
                                                    maxLines: 2,
                                                    overflow: TextOverflow
                                                        .ellipsis,
                                                    style: _gaya(13,
                                                        FontWeight.w600)),
                                                const SizedBox(height: 4),
                                                Text(sub,
                                                    maxLines: 1,
                                                    overflow: TextOverflow
                                                        .ellipsis,
                                                    style: _gaya(
                                                        11,
                                                        FontWeight.w400,
                                                        _variant)),
                                              ]),
                                        ),
                                      ]),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _cekKontenSekali() async {
    if (!mounted) return;
    var selesai = false;
    try {
      final js = _p.id == 'youtube'
          ? "(function(){var l=document.querySelectorAll('ytm-rich-item-renderer, ytm-video-with-context-renderer, ytm-item-section-renderer, ytd-rich-item-renderer, ytd-video-renderer, ytd-grid-video-renderer');var n=0;for(var i=0;i<l.length;i++){if(l[i].offsetHeight>0)n++;}return document.readyState+':'+n+':'+l.length+':'+(document.body?document.body.children.length:0);})()"
          : "document.readyState + ':0:0:' + (document.body ? document.body.children.length : 0)";
      final r = await _ctrl
          .runJavaScriptReturningResult(js)
          .timeout(const Duration(seconds: 2));
      final t = r.toString().replaceAll('"', '');
      _diagJs = t;
      final bag = t.split(':');
      final items = bag.length > 1 ? (int.tryParse(bag[1]) ?? 0) : 0;
      final kids = bag.length > 3 ? (int.tryParse(bag[3]) ?? 0) : 0;
      selesai = items > 0 ||
          (bag.isNotEmpty && bag[0] == 'complete' && kids > 3);
      if (items > 0 && _feedKosongMentok) {
        setState(() => _feedKosongMentok = false);
      }
      if (_p.id == 'youtube' &&
          (_url.contains('www.youtube.com') || _url.contains('charts.youtube.com')) &&
          items == 0 &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          kids > 3 &&
          !_sudahAutoReload) {
        // Dokumen lengkap tapi kartu video nol (mis. cookie
        // WebView baru setelah pasang ulang): muat ulang sekali —
        // cookie dari muatan pertama kini sudah terbentuk. Hanya
        // beranda dan halaman hasil pencarian.
        final jalur = Uri.tryParse(_url)?.path ?? '';
        if (jalur.isEmpty || jalur == '/' || jalur == '/results') {
          _sudahAutoReload = true;
          _tandaiMuatBaru();
          _sudahAutoReload = true;
          _ctrl.reload();
          return;
        }
      }
      if (_p.id == 'youtube' &&
          (_url.contains('www.youtube.com') || _url.contains('charts.youtube.com')) &&
          items == 0 &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          kids > 3 &&
          _sudahAutoReload &&
          !_sudahTrending &&
          ((Uri.tryParse(_url)?.path ?? '').isEmpty ||
              (Uri.tryParse(_url)?.path ?? '') == '/')) {
        // Muat ulang pun tetap kosong: coba sumber grafik
        // resmi ala Rave (Charts TrendingVideos RightNow,
        // bisa dibuka tanpa login) sekali. Panel feed native
        // tetap penyelamat terakhir bila ini pun kosong.
        _sudahTrending = true;
        _tandaiMuatBaru();
        _sudahTrending = true;
        _ctrl.loadRequest(Uri.parse(
            'https://charts.youtube.com/charts/TrendingVideos/RightNow'));
        return;
      }
      if (_p.id == 'youtube' &&
          (_url.contains('www.youtube.com') || _url.contains('charts.youtube.com')) &&
          items == 0 &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          kids > 3 &&
          _sudahAutoReload &&
          _sudahTrending &&
          !_feedKosongMentok) {
        // Semua penyelamatan otomatis habis dan masih kosong:
        // tampilkan jalan keluar yang bisa diketuk pengguna.
        setState(() => _feedKosongMentok = true);
        _muatFeedNative();
      }
      if (selesai &&
          ((_url.contains('www.youtube.com') || _url.contains('charts.youtube.com')) || items > 0)) {
        _timerCekKonten?.cancel();
      }
      if (_p.id == 'youtube' &&
          _url.contains('m.youtube.com') &&
          items == 0 &&
          bag.length > 2 &&
          bag[2] == '0' &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          !_sudahDesktop) {
        // Placeholder kosong sama sekali (total kartu 0, mis.
        // belum ada riwayat/cookie): muat ulang tidak menolong —
        // langsung ke desktop yang feed-nya dari server.
        _sudahDesktop = true;
        try {
          SharedPreferences.getInstance()
              .then((p) => p.setBool('ntn_ytDesktop', true));
        } catch (_) {}
        _tandaiMuatBaru();
        _ctrl.setUserAgent(_uaDesktop);
        _ctrl.loadRequest(Uri.parse('https://www.youtube.com/'));
        return;
      }
      if (_p.id == 'youtube' &&
          _url.contains('m.youtube.com') &&
          items == 0 &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          !_sudahAutoReload) {
        // Selesai tapi feed kosong: muat ulang sekali — sesi/cookie
        // dari muatan pertama kini sudah terbentuk.
        _sudahAutoReload = true;
        _tandaiMuatBaru();
        _sudahAutoReload = true;
        _ctrl.reload();
        return;
      }
      if (_p.id == 'youtube' &&
          _url.contains('m.youtube.com') &&
          items == 0 &&
          bag.isNotEmpty &&
          bag[0] == 'complete' &&
          _sudahAutoReload &&
          !_sudahDesktop) {
        // Muat ulang pun tetap kosong: pindah sendiri ke YouTube
        // desktop (feed-nya datang langsung dari server) dan ingat
        // pilihan ini untuk kunjungan berikutnya.
        _sudahDesktop = true;
        try {
          SharedPreferences.getInstance()
              .then((p) => p.setBool('ntn_ytDesktop', true));
        } catch (_) {}
        _tandaiMuatBaru();
        _ctrl.setUserAgent(_uaDesktop);
        _ctrl.loadRequest(Uri.parse('https://www.youtube.com/'));
        return;
      }
    } catch (_) {}
    if (!mounted || !selesai || !_sedangMuat) return;
    _sudahAutoReload = false;
    _sedangMuat = false;
    _muatTimer?.cancel();
    _timerCekKonten?.cancel();
    setState(() {
      _muat = 100;
      _gagalMuat = false;
    });
  }

  /// Kompatibilitas: jadwalkan ulang tenggat dari jangkar pertama
  /// (tidak pernah menggeser deadline awal muatan ini).
  void _mulaiTimerMuat() => _jadwalkanBatasMuat();

  void _keAlamat(String teks) {
    var t = teks.trim();
    if (t.isEmpty) return;
    if (!t.contains('://')) {
      if (t.contains('.') && !t.contains(' ')) {
        t = 'https://$t';
      } else {
        t = 'https://www.google.com/search?q=${Uri.encodeComponent(t)}';
      }
    }
    _tandaiMuatBaru();
    _ctrl.loadRequest(Uri.parse(t));
  }

  /// Auto-connect: begitu URL video terdeteksi (YouTube /watch?v= atau
  /// /shorts/, Netflix /watch/<id>), langsung catat riwayat, tulis status
  /// ruang, dan pindah ke Ruang Nonton — tanpa tombol manual.
  void _cekAutoConnect(String url) {
    if (_sedangPindah) return;
    final _Video v;
    final String platId;
    if (_p.id == 'youtube') {
      final vid = _videoIdYtDariLink(url);
      if (vid == null || vid.isEmpty || vid == _sudahAutoId) return;
      platId = 'youtube';
      v = _Video(
        id: vid,
        judul: _judul.isNotEmpty ? _judulBersihYt(_judul) : 'YouTube',
        platform: 'YouTube',
        link: 'https://www.youtube.com/watch?v=$vid',
        thumb: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
      );
    } else if (_p.id == 'netflix') {
      final mid = _idNetfDariLink(url);
      if (mid == null || mid.isEmpty || mid == _sudahAutoId) return;
      platId = 'netflix';
      v = _Video(
        id: mid,
        judul: _judul.isNotEmpty ? _judul : 'Netflix',
        platform: 'Netflix',
        link: 'https://www.netflix.com/watch/$mid',
      );
    } else {
      return;
    }
    _sudahAutoId = v.id;
    _sedangPindah = true;
    _webDariJelajah = _ctrl;
    _urlWebDariJelajah = _url;
    _catatRiwayatMedia(v);
    _tulisStatusAwalMedia(v, platId);
    if (!mounted) return;
    if (widget.dariRuang) {
      Navigator.pop(context, v);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => RuangNontonPage(
                video: v, webAwal: _ctrl)),
      );
    }
  }

  void _bukaRuangBareng() {
    final url = _url.isEmpty ? _p.urlAwal : _url;
    final v = _Video(
      judul: _judul.isEmpty ? _p.nama : _judul,
      platform: _p.nama,
      link: url,
      thumb: _thumbUntuk(url, ''),
    );
    _webDariJelajah = _ctrl;
    _urlWebDariJelajah = _url;
    if (widget.dariRuang) {
      Navigator.pop(context, v);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => RuangNontonPage(
                video: v, webAwal: _ctrl)),
      );
    }
  }

  Widget _kepalaWeb() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(bottom: BorderSide(color: _outlineVar)),
        ),
        child: Row(children: [
          Material(
            color: _containerHigh,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.pop(context),
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Icon(Icons.chevron_left_rounded,
                    color: Colors.white, size: 26),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(children: [
              Text(_p.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gaya(15, FontWeight.w700)),
              Text(_p.domain,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gaya(12, FontWeight.w400, _variant)),
            ]),
          ),
          IconButton(
            onPressed: () => _ctrl.reload(),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ]),
      );

  Widget _bilahAlamat() => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(bottom: BorderSide(color: _outlineVar)),
        ),
        child: Row(children: [
          Expanded(
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: _containerHigh,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _outlineVar),
              ),
              child: TextField(
                controller: _alamatCtrl,
                style: _gaya(14, FontWeight.w400),
                cursorColor: Colors.white,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                onSubmitted: _keAlamat,
                decoration: InputDecoration(
                  hintText: 'Ketik alamat atau cari…',
                  hintStyle: _gaya(14, FontWeight.w400, _variant),
                  prefixIcon: const Icon(Icons.lock_outline_rounded,
                      color: _variant, size: 18),
                  suffixIcon: IconButton(
                    onPressed: () => _ctrl.reload(),
                    icon: const Icon(Icons.refresh_rounded,
                        color: _variant, size: 20),
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final webBebas = _p.id == 'web';
    return Column(children: [
      if (!widget.tertanam) _kepalaWeb(),
      if (webBebas) _bilahAlamat(),
      Expanded(
        // WebView sebagai kartu melayang di atas latar gradasi kabur,
        // seperti halaman platform di Rave.
        child: Padding(
          padding: _p.id == 'youtube'
              ? EdgeInsets.zero
              : EdgeInsets.fromLTRB(10, webBebas ? 4 : 10, 10, 10),
          child: ClipRRect(
            borderRadius:
                BorderRadius.circular(_p.id == 'youtube' ? 0 : 18),
            child: Stack(fit: StackFit.expand, children: [
              const Positioned.fill(child: _RaveMeshBackground()),
              WebViewWidget(controller: _ctrl),
              if (widget.tertanam)
                Positioned(
                  left: 10,
                  top: 10,
                  child: Material(
                    color: Colors.white,
                    elevation: 6,
                    shadowColor: Colors.black45,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context),
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(Icons.chevron_left_rounded,
                            color: _surface, size: 26),
                      ),
                    ),
                  ),
                ),
              if (_sedangMuat && !_gagalMuat)
                IgnorePointer(
                  child: Stack(children: [
                    Positioned.fill(
                      child: ClipRect(
                        child: BackdropFilter(
                          filter:
                              ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                              color:
                                  Colors.white.withValues(alpha: 0.05)),
                        ),
                      ),
                    ),
                    const Center(child: _LoaderNadi(ukuran: 40)),
                  ]),
                ),
              if (_feedKosongMentok && !_gagalMuat) _panelFeedNative(),
              if (_gagalMuat)
                Center(
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14)),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off_rounded,
                          color: Colors.white70, size: 30),
                      const SizedBox(height: 10),
                      const Text(
                        'Halaman tidak bisa dimuat. Periksa koneksi lalu coba lagi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _gagalMuat = false;
                              _muat = 0;
                            });
                            _sudahAutoReload = false;
                            _tandaiMuatBaru();
                            _ctrl.reload();
                          },
                          child: const Text('Coba lagi'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: () => _bukaDiBrowser(context, _p.urlAwal),
                          child: const Text('Buka di browser'),
                        ),
                      ]),
                    ]),
                  ),
                ),
              if (_adaKonten && _p.id != 'youtube' && _p.id != 'netflix')
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Material(
                    color: Colors.white,
                    elevation: 6,
                    shadowColor: Colors.black45,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _bukaRuangBareng,
                      child: const SizedBox(
                        width: 54,
                        height: 54,
                        child: Icon(Icons.play_arrow_rounded,
                            color: _rose, size: 30),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _TabYT extends StatelessWidget {
  final IconData ikon;
  final String label;
  final Color warna;
  const _TabYT(this.ikon, this.label, this.warna);

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(ikon, color: warna, size: 24),
        Text(label, style: _gaya(12, FontWeight.w400, warna)),
      ]);
}

// ----------------------------------------------------------- Ruang Nonton

class RuangNontonPage extends StatefulWidget {
  final _Video? video;

  // Tidak ada fullscreen otomatis: video dibuka inline di ruang,
  // layar penuh hanya dari tombol pada overlay bila ditekan pengguna.

  /// Controller WebView jelajah yang diadopsi ruang untuk Netflix/web:
  /// pemutar yang sama dipakai ulang tanpa muat ulang. YouTube TIDAK
  /// memakai ini — di ruang ia memakai pemutar IFrame tersendiri (§5).
  /// Null bila ruang dibuka langsung.
  final WebViewController? webAwal;
  const RuangNontonPage(
      {super.key, this.video, this.webAwal});

  @override
  State<RuangNontonPage> createState() => _RuangNontonState();
}

class _RuangNontonState extends State<RuangNontonPage>
    with WidgetsBindingObserver {
  _Video? video;
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String fotoA = '';
  String fotoP = '';

  bool putar = true;
  int posisi = 0;
  Timer? timer;

  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<Map<String, dynamic>> pesan = [];
  bool sebut = false;
  bool disukai = false;
  bool keluarLoading = false;

  // --- Mesin sinkron nobar (Firebase Realtime Database) ---
  bool browserAktif = false;
  WebViewController? _web;
  bool _webSiap = false;
  int _webMuat = 100;
  String _urlWeb = '';
  String _judulHalaman = '';
  String _uid = '';
  String _platId = 'web';
  String _roomAktif = 'ell-ubill-berdua';
  DatabaseReference? _refRuang;
  StreamSubscription<DatabaseEvent>? _langgananRuang;
  StreamSubscription<DatabaseEvent>? _langgananChat;
  DateTime _terakhirKirim = DateTime.fromMillisecondsSinceEpoch(0);
  bool _puterDb = false;
  bool _bufferingDb = false;
  double _posisiDb = 0;

  // --- Mode pemutar native (YouTube/Netflix lewat <video> asli) ---
  String _videoIdYt = '';
  String _videoIdNf = '';
  bool _nfMain = true;
  bool _nfBuffer = true;
  double _nfPos = 0;
  double _nfDur = 0;
  double _nfRate = 1;
  int _nfVolLokal = 80;
  double _nfVolTerakhir = 80;
  bool _nfBisu = false;
  bool _ytSiap = false;
  bool _ytMain = true;
  bool _ytBuffer = true;
  double _ytPos = 0;
  double _ytDur = 0;
  double _ytRate = 1;
  int _ytVolLokal = 80;
  double _ytVolTerakhir = 80;
  bool _ytBisu = false;
  DateTime _remoteSampai = DateTime.fromMillisecondsSinceEpoch(0);
  bool _tahanBuffer = false;
  bool _partnerBuffer = false;
  bool _overlayTampil = false;
  Timer? _timerOverlay;
  double? _geserPos;
  String _labelGeser = '';
  Timer? _timerLabel;
  bool _layarPenuh = false;
  String _ytAuthor = '';
  bool _ytIklan = false;
  bool _webDipakaiYtIframe = false;
  bool _ytModeNative = false;
  bool _obrolanSesiBaru = false;
  // --- Mode stream langsung (pola Rave: extractor + player sendiri) ---
  bool _ytModeStream = false;
  bool _streamMencoba = false;
  bool _streamPernahMain = false;
  String _streamVideoIdAktif = '';
  String _streamGagalVideoId = '';
  String _streamAudioUrl = '';
  String _streamErrorTerakhir = '';
  String _streamMuxedUrl = '';
  bool _streamCobaMuxed = false;
  bool _streamViaServer = false;
  String _serverUrl = '';
  String _serverToken = '';
  String get _serverTokenAktif =>
      _serverToken.isNotEmpty ? _serverToken : _serverTokenBawaan;
  String get _serverUrlAktif =>
      _serverUrl.isNotEmpty ? _serverUrl : _serverUrlBawaan;
  double _streamMulaiTertunda = 0;
  int _streamGenerasi = 0;
  Player? _streamPlayer;
  VideoController? _streamVideoCtrl;
  final List<StreamSubscription<dynamic>> _subStream = [];
  List<dynamic> _streamVideoOnly = [];
  DateTime _streamUiTerakhir = DateTime.fromMillisecondsSinceEpoch(0);
  List<String> _ytKualitasTersedia = const [];
  String _ytKualitasAktif = '';
  String _ytKualitasDipilih = '';
  bool _gagalMuatWeb = false;
  double _seekAwal = 0;
  bool _sudahSeekAwal = false;
  String _ccPilihan = 'off';
  bool _pemutarTersembunyi = false;
  bool _gagalNf = false;
  bool _ccNyala = false;
  int _belumDibaca = 0;
  int _tandaBacaTs = 0;
  bool _chatTerbuka = false;
  bool _panelChatBuka = false;
  String _kehadiranRoom = '';
  StreamSubscription<DatabaseEvent>? _subPeserta;
  int _jumlahPeserta = 0;
  Timer? _timerLevel;
  bool _akuBicara = false;
  bool _pasanganBicara = false;
  bool _sedangDuck = false;
  bool _rayAktifYt = true;
  DateTime _terakhirHistori = DateTime.fromMillisecondsSinceEpoch(0);

  // --- Suara nobar (WebRTC peer-to-peer, sinyal lewat RTDB) ---
  bool _suaraAktif = false;
  bool _suaraSambung = false;
  RTCPeerConnection? _pc;
  MediaStream? _streamLokal;
  final RTCVideoRenderer _rendererJauh = RTCVideoRenderer();
  bool _rendererSiap = false;
  bool _sudahOffer = false;
  bool _sudahJawab = false;
  bool _remoteTerapkan = false;
  final List<RTCIceCandidate> _antreanEs = [];
  StreamSubscription<DatabaseEvent>? _subSinyalSuara;
  StreamSubscription<DatabaseEvent>? _subEsSuara;
  String _uidPasanganSuara = '';

  // Pengaturan ruang (tersimpan di ntn_ruang)
  bool modeAntre = false;
  bool sponsor = true;
  bool dewasa = true;
  bool terjemah = false;
  bool pip = true;
  bool bisukan = false;
  bool mic = true;
  bool kamera = false;
  double volume = 80;

  int get durasi => video == null ? 0 : _detikDariDurasi(video!.durasi);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    video = widget.video;
    final d = durasi;
    posisi = d > 0 ? d * 38 ~/ 100 : 0;
    timer = Timer.periodic(const Duration(seconds: 1), (_) => _detik());
    try {
      final uidAwal = FirebaseAuth.instance.currentUser?.uid;
      _uid = uidAwal ?? '';
    } catch (_) {
      _uid = '';
    }
    _roomAktif = _roomIdDari(namaA, namaP);
    _platId = video != null && video!.link.isNotEmpty
        ? _idDariUrl(video!.link)
        : 'web';
    browserAktif = video != null && video!.link.isNotEmpty;
    _videoIdYt = video != null
        ? (_videoIdYtDariLink(video!.link) ??
            (video!.id.length == 11 && _platId == 'youtube'
                ? video!.id
                : ''))
        : '';
    _videoIdNf = video != null
        ? (_idNetfDariLink(video!.link) ??
            (_platId == 'netflix' ? video!.id : ''))
        : '';
    _seekAwal = video?.posisiAwal ?? 0;
    if (browserAktif) {
      final wa = widget.webAwal;
      if (_modeYt) {
        // YouTube di ruang: stream langsung (pola Rave) dulu, turun
        // ke IFrame bila extractor gagal. WebView jelajah m.youtube
        // tidak diadopsi (tetap tempat tunneling & auto-connect).
        _muatYtJalur(_videoIdYt, _seekAwal);
      } else if (wa != null) {
        _adopsiWeb(wa, video!.link);
      } else {
        _siapkanWeb(video!.link);
      }
    }
    if (_modeYt || _modeNf) _wakelock(true);
    // Nonton baru selalu mulai dari obrolan kosong: riwayat chat sesi
    // sebelumnya tidak disambung ke tontonan ini.
    _obrolanSesiBaru = video != null;
    _mulaiSinkron();
    if (video != null) _hapusObrolanServer();
    _muat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _flushCookie();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    _langgananRuang?.cancel();
    _langgananChat?.cancel();
    _subPeserta?.cancel();
    _timerOverlay?.cancel();
    _timerLabel?.cancel();
    _musnahkanStream();
    _stopTimerLevel();
    _lepasKehadiran();
    _wakelock(false);
    if (_layarPenuh) {
      try {
        SystemChrome.setPreferredOrientations(
            [DeviceOrientation.portraitUp]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
            overlays: SystemUiOverlay.values);
      } catch (_) {}
    }
    if (_penerusSinkronWeb == _dariJs) _penerusSinkronWeb = null;
    _matikanSuara();
    _rendererJauh.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _detik() {
    if (_modeYt || _modeNf) return; // posisi digerakkan laporan pemutar
    if (!mounted || !putar || video == null) return;
    final d = durasi;
    if (d > 0 && posisi >= d) {
      setState(() => putar = false);
      return;
    }
    setState(() => posisi++);
    _kirimStatus();
  }

  Future<void> _muat() async {
    final prefs = await SharedPreferences.getInstance();
    _serverUrl = (prefs.getString('ntn_serverUrl') ?? '').trim();
    _serverToken = (prefs.getString('ntn_serverToken') ?? '').trim();
    final pasangan = await _muatPasangan();
    List<Map<String, dynamic>> daftarPesan = [];
    try {
      final v = jsonDecode(prefs.getString('ntn_obrolan') ?? '[]');
      if (v is List) {
        daftarPesan = v
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    Map<String, dynamic> ruang = {};
    try {
      final v = jsonDecode(prefs.getString('ntn_ruang') ?? '{}');
      if (v is Map) ruang = Map<String, dynamic>.from(v);
    } catch (_) {}
    final sudahSuka = video != null &&
        _bacaDisukai(prefs).any((e) => _kunciVideo(e) == _kunciVideo(video!));
    if (!mounted) return;
    setState(() {
      namaA = pasangan.a;
      namaP = pasangan.p;
      fotoA = pasangan.fotoA;
      fotoP = pasangan.fotoP;
      pesan = _obrolanSesiBaru ? <Map<String, dynamic>>[] : daftarPesan;
      disukai = sudahSuka;
      modeAntre = ruang['mode'] == 'antre';
      sponsor = ruang['sponsor'] != false;
      dewasa = ruang['dewasa'] != false;
      terjemah = ruang['terjemah'] == true;
      pip = ruang['pip'] != false;
      bisukan = ruang['bisukan'] == true;
      mic = ruang['mic'] != false;
      kamera = ruang['kamera'] == true;
      volume = (ruang['volume'] as num?)?.toDouble() ?? 80;
      _ytVolTerakhir = volume;
      _nfVolTerakhir = volume;
      _rayAktifYt =
          _bacaSetelan(prefs)['backgroundTheme'] != 'Gelap Pekat';
    });
    if (_obrolanSesiBaru) _simpanPesan();
    if (_modePlayerBaru) _kontrol('volume', volume);
    try {
      final uidBaru = FirebaseAuth.instance.currentUser?.uid;
      if (uidBaru != null) _uid = uidBaru;
    } catch (_) {}
    _platId = video != null && video!.link.isNotEmpty
        ? _idDariUrl(video!.link)
        : _platId;
    final ridBaru = _roomIdDari(namaA, namaP);
    if (ridBaru != _roomAktif) {
      _roomAktif = ridBaru;
      _mulaiSinkron();
    }
    _pasangKehadiran();
    final vv = video;
    if (vv != null && vv.link.isNotEmpty) {
      _simpanKeRiwayat(vv.link, vv.judul);
      try {
        if (Firebase.apps.isNotEmpty) {
          final kunciHistori = _mediaIdPlayer.isNotEmpty
              ? _mediaIdPlayer
              : 'v${vv.link.hashCode.abs()}';
          FirebaseDatabase.instance
              .ref('watch_history/$_roomAktif/$kunciHistori')
              .set({
            'platform': _platId,
            'videoId': _mediaIdPlayer,
            'mediaId': _mediaIdPlayer,
            'videoUrl': vv.link,
            'title': vv.judul,
            'thumb': _thumbUntuk(vv.link, vv.thumb),
            'timestamp': ServerValue.timestamp,
            'lastPosition': vv.posisiAwal,
          });
        }
      } catch (_) {}
    }
    _scrollBawah(langsung: true);
  }

  /// Kosongkan obrolan lokal (termasuk bubble gambar sesi lalu) supaya
  /// tidak tersambung ke tontonan baru.
  void _bersihkanObrolan() {
    if (pesan.isNotEmpty) setState(() => pesan = []);
    _simpanPesan();
  }

  /// Hapus node messages RTDB ruang supaya kedua HP mulai dari kosong.
  void _hapusObrolanServer() {
    try {
      _refRuang?.child('messages').remove().catchError((_) => null);
    } catch (_) {}
  }

  Future<void> _simpanPesan() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_obrolan', jsonEncode(pesan));
  }

  Future<void> _simpanRuang() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'ntn_ruang',
      jsonEncode({
        'mode': modeAntre ? 'antre' : 'langsung',
        'sponsor': sponsor,
        'dewasa': dewasa,
        'terjemah': terjemah,
        'pip': pip,
        'bisukan': bisukan,
        'mic': mic,
        'kamera': kamera,
        'volume': volume,
      }),
    );
  }

  void _scrollBawah({bool langsung = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      if (langsung) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      } else {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String get _handleA =>
      '@${namaA.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';
  String get _handleP =>
      '@${namaP.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';

  void _kirim() {
    final teks = _inputCtrl.text.trim();
    if (teks.isEmpty) {
      _toastDi(context, 'Mikrofon aktif');
      return;
    }
    _inputCtrl.clear();
    final ref = _refRuang;
    if (ref != null) {
      ref.child('messages').push().set({
        'senderId': _uid,
        'text': teks,
        'timestamp': ServerValue.timestamp,
      }).catchError((_) => null);
    }
    setState(() {
      pesan.add({'aku': true, 'teks': teks, 'reaksi': '', 'gambar': ''});
    });
    _simpanPesan();
    _scrollBawah();
  }

  Future<void> _reaksiPesan(int i) async {
    final prefs = await SharedPreferences.getInstance();
    final emoji = prefs.getString('ntn_reaksi') ?? '❤';
    setState(() => pesan[i]['reaksi'] = emoji);
    _simpanPesan();
  }

  Future<void> _sukaToggle() async {
    final v = video;
    if (v == null) {
      _toastDi(context, 'Belum ada video dipilih');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final daftar = _bacaDisukai(prefs);
    final kunci = _kunciVideo(v);
    final ada = daftar.any((e) => _kunciVideo(e) == kunci);
    setState(() => disukai = !ada);
    if (ada) {
      daftar.removeWhere((e) => _kunciVideo(e) == kunci);
      _toastDi(context, 'Dihapus dari Disukai');
    } else {
      daftar.add(v.id.isEmpty ? v.salin(id: kunci) : v);
      _toastDi(context, 'Ditambahkan ke Disukai');
    }
    await _tulisDisukai(daftar);
  }


  /// Adopsi controller jelajah bila ada (player yang sama, tanpa muat
  /// ulang), selain itu muat URL di WebView ruang yang sudah ada / baru.
  void _adopsiAtauMuat(String url) {
    final holder = _webDariJelajah;
    _webDariJelajah = null;
    if (_idDariUrl(url) == 'youtube') {
      final vid = _videoIdYtDariLink(url) ?? _videoIdYt;
      if (vid.isNotEmpty) {
        _penerusSinkronWeb = null;
        _muatYtJalur(vid, _seekAwal);
        return;
      }
    }
    _ytModeStream = false;
    _musnahkanStream();
    if (holder != null) {
      _adopsiWeb(holder, url);
      return;
    }
    final u = url.startsWith('http') ? url : 'https://$url';
    if (_web == null) {
      _siapkanWeb(u);
    } else if (_urlWeb != u) {
      _web!.loadRequest(Uri.parse(u));
    }
  }

  void _adopsiWeb(WebViewController c, String url) {
    _web = c;
    _webSiap = true;
    _penerusSinkronWeb = _dariJs;
    _webDipakaiYtIframe = false;
    _pasangDelegateRuang(c);
    try {
      final plat = c.platform;
      if (plat is AndroidWebViewController) {
        plat.setMediaPlaybackRequiresUserGesture(false);
        _izinkanCookiePihakKetiga(c);
      }
    } catch (_) {}
    final u = url.startsWith('http') ? url : 'https://$url';
    _urlWeb = u;
    if (_urlWebDariJelajah != u) {
      c.loadRequest(Uri.parse(u));
    }
    _urlWebDariJelajah = '';
  }

  Future<void> _gantiVideo() async {
    final v = await Navigator.push<_Video>(
      context,
      MaterialPageRoute(
          builder: (_) => const PemilihPlatformPage(dariRuang: true)),
    );
    if (v == null || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_videoTerakhir', jsonEncode(v.keJson()));
    if (!mounted) return;
    final adaLink = v.link.isNotEmpty;
    setState(() {
      video = v;
      browserAktif = adaLink;
      putar = true;
      final d = _detikDariDurasi(v.durasi);
      posisi = d > 0 ? d * 38 ~/ 100 : 0;
      disukai =
          _bacaDisukai(prefs).any((e) => _kunciVideo(e) == _kunciVideo(v));
      if (adaLink) {
        _platId = _idDariUrl(v.link);
        _urlWeb = v.link;
        _judulHalaman = v.judul;
      }
    });
    if (adaLink) {
      final idYtBaru = _videoIdYtDariLink(v.link);
      final idNfBaru = _idNetfDariLink(v.link);
      final platBaru = _idDariUrl(v.link);
      if (platBaru == 'netflix' && idNfBaru != null) {
        _videoIdNf = idNfBaru;
        _videoIdYt = '';
        _seekAwal = v.posisiAwal;
        _sudahSeekAwal = false;
        _adopsiAtauMuat(v.link);
        _wakelock(true);
      } else if (platBaru == 'youtube' && idYtBaru != null) {
        _videoIdNf = '';
        _videoIdYt = idYtBaru;
        _ytPos = v.posisiAwal;
        _seekAwal = v.posisiAwal;
        _sudahSeekAwal = false;
        _adopsiAtauMuat('https://www.youtube.com/watch?v=$idYtBaru');
        _wakelock(true);
      } else {
        _videoIdYt = '';
        _videoIdNf = _idNetfDariLink(v.link) ?? '';
        _seekAwal = v.posisiAwal;
        _sudahSeekAwal = false;
        _adopsiAtauMuat(v.link);
      }
      _bersihkanObrolan();
      _hapusObrolanServer();
      _kirimStatus(paksa: true);
      _simpanKeRiwayat(v.link, v.judul);
    }
  }

  Future<void> _pilihGambar(ImageSource sumber) async {
    final x = await ImagePicker().pickImage(source: sumber);
    if (x == null || !mounted) return;
    setState(() =>
        pesan.add({'aku': true, 'teks': '', 'reaksi': '', 'gambar': x.path}));
    _simpanPesan();
    _scrollBawah();
  }

  Widget _tombolKepala(IconData ikon, VoidCallback onTap, {String? badge}) =>
      SizedBox(
        width: 36,
        height: 36,
        child: Stack(clipBehavior: Clip.none, children: [
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: onTap,
            icon: Icon(ikon, color: Colors.white, size: 24),
          ),
          if (badge != null)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: _surfaceBright,
                  shape: BoxShape.circle,
                ),
                child: Text(badge,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      );

  Widget _kepala() => Container(
        // Ruang di bawah status bar supaya tombol X/gear tidak tertutup.
        padding: EdgeInsets.fromLTRB(
            12, 10 + MediaQuery.paddingOf(context).top, 12, 10),
        color: _surface,
        child: Row(children: [
          _tombolKepala(Icons.close, _keluarDialog),
          const SizedBox(width: 6),
          _tombolKepala(
              _suaraAktif ? Icons.mic_rounded : Icons.mic_off_rounded,
              _toggleSuara),
          const Spacer(),
          _tombolKepala(Icons.search, _gantiVideo),
          const SizedBox(width: 6),
          _tombolKepala(Icons.group_outlined, _pesertaSheet, badge: '2'),
        ]),
      );

  // ---------------------------------------------------------- Sinkron nobar
  // Semua platform web diputar di WebView yang sama di sini. JavaScript di
  // halaman melapor lewat SyncBridge; perubahan dikirim ke Firebase
  // Realtime Database di watch_rooms/{roomId} agar kedua akun sinkron.
  Future<void> _kontrol(String perintah, [double detik = 0]) async {
    if (_ytModeStream && _modeYt) {
      await _kontrolStream(perintah, detik);
      return;
    }
    final c = _web;
    if (c == null) return;
    try {
      await c.runJavaScript(
          'window.__ellCtrl && window.__ellCtrl("$perintah", $detik)');
    } catch (_) {}
  }

  Future<double?> _posisiLokal() async {
    final c = _web;
    if (c == null) return null;
    try {
      final r = await c.runJavaScriptReturningResult(
          "(function(){var v=document.querySelector('video')||document.querySelector('audio');return v?(v.currentTime||0):-1;})()");
      if (r is num) return r.toDouble();
    } catch (_) {}
    return null;
  }

  /// Kompensasi delay jaringan: posisi tujuan = posisi pasangan ditambah
  /// selisih waktu sejak update terakhir. Seek hanya bila meleset > 2 detik.
  Future<void> _kompensasiPosisi(double posDb, Object? updatedAt) async {
    final lokal = await _posisiLokal();
    if (lokal == null || lokal < 0) return;
    var target = posDb;
    if (updatedAt is num) {
      final delay =
          (DateTime.now().millisecondsSinceEpoch - updatedAt.toInt()) /
              1000.0;
      if (delay > 0 && delay < 3600) target = posDb + delay;
    }
    if ((target - lokal).abs() > 2) _kontrol('seek', target);
  }

  /// Judul asli dari halaman platform (document.title): bersihkan akhiran
  /// YouTube, lalu perbarui video.judul bila berbeda supaya pil bawah,
  /// panel detail, dan riwayat selalu memakai judul asli halaman.
  void _perbaruiJudulDariHalaman(String mentah) {
    var j = mentah.trim();
    if (_platId == 'youtube') j = _judulBersihYt(j);
    if (j.isEmpty) return;
    _judulHalaman = j;
    if (j == 'YouTube' || j == 'Netflix') return;
    final v = video;
    if (v != null && j != v.judul && (_modeYt || _modeNf)) {
      final nv = v.salin(judul: j);
      if (mounted) {
        setState(() => video = nv);
      } else {
        video = nv;
      }
      _catatRiwayatMedia(nv);
    }
  }

  void _dariJs(String pesanJs) {
    Map<String, dynamic> m;
    try {
      m = Map<String, dynamic>.from(jsonDecode(pesanJs) as Map);
    } catch (_) {
      return;
    }
    final ev = (m['event'] ?? '').toString();
    final judul = (m['title'] ?? '').toString();
    final url = (m['url'] ?? '').toString();
    final iklan = m['ad'] == true;
    if (_ytModeStream) return; // laporan stream ditangani listener player
    if (judul.isNotEmpty) _perbaruiJudulDariHalaman(judul);
    if (url.isNotEmpty) _urlWeb = url;
    if (!mounted) return;
    setState(() {
      _puterDb = m['playing'] == true;
      _bufferingDb = m['buffering'] == true || iklan;
      _posisiDb = (m['position'] as num?)?.toDouble() ?? _posisiDb;
      putar = _puterDb;
      if (_modeYt) {
        _ytMain = _puterDb;
        _ytBuffer = _bufferingDb;
        _ytIklan = iklan;
        _ytSiap = true;
        _ytPos = _posisiDb;
        final durM = (m['duration'] as num?)?.toDouble() ?? 0;
        if (durM > 0) _ytDur = durM;
        final rateM = (m['rate'] as num?)?.toDouble();
        if (rateM != null && rateM > 0) _ytRate = rateM;
        final volM = (m['volume'] as num?)?.toInt();
        if (volM != null) _ytVolLokal = volM;
        _ytBisu = m['muted'] == true;
        final penulis = (m['author'] ?? '').toString();
        if (penulis.isNotEmpty) _ytAuthor = penulis;
        if (url.isNotEmpty) {
          final vidMentah = _videoIdYtDariLink(url);
          if (vidMentah != null &&
              vidMentah.isNotEmpty &&
              vidMentah != _videoIdYt) {
            _videoIdYt = vidMentah;
            final vv = video;
            if (vv != null) {
              video = vv.salin(
                  id: vidMentah,
                  link: 'https://www.youtube.com/watch?v=$vidMentah',
                  thumb:
                      'https://i.ytimg.com/vi/$vidMentah/hqdefault.jpg');
            }
          }
        }
      }
      if (_modeNf) {
        _nfMain = _puterDb;
        _nfBuffer = _bufferingDb;
        _nfPos = _posisiDb;
        final durM = (m['duration'] as num?)?.toDouble() ?? 0;
        if (durM > 0) _nfDur = durM;
        final rateM = (m['rate'] as num?)?.toDouble();
        if (rateM != null && rateM > 0) _nfRate = rateM;
        final volM = (m['volume'] as num?)?.toInt();
        if (volM != null) _nfVolLokal = volM;
        _nfBisu = m['muted'] == true;
        final errVideo = (m['videoError'] as num?)?.toInt() ?? 0;
        if (errVideo != 0 && _urlWeb.contains('/watch/')) _gagalNf = true;
        final midDariUrl = _idNetfDariLink(url);
        if (midDariUrl != null &&
            midDariUrl.isNotEmpty &&
            midDariUrl != _videoIdNf) {
          _videoIdNf = midDariUrl;
          final vv = video;
          if (vv != null) {
            video = vv.salin(
                id: midDariUrl,
                link: 'https://www.netflix.com/watch/$midDariUrl');
          }
        }
      }
    });
    if (DateTime.now().isBefore(_remoteSampai)) return;
    _kirimStatus(
        paksa: ev == 'play' ||
            ev == 'pause' ||
            ev == 'seek' ||
            ev == 'waiting' ||
            ev == 'playing');
  }

  /// Laporan status dari halaman IFrame YouTube (SyncBridge halaman
  /// embed): perbarui field _yt*, daftar kualitas, dan tangani
  /// ready/error. Kontrol balik tetap lewat _kontrol/__ellCtrl.
  void _dariYt(String pesanJs) {
    Map<String, dynamic> m;
    try {
      m = Map<String, dynamic>.from(jsonDecode(pesanJs) as Map);
    } catch (_) {
      return;
    }
    final ev = (m['event'] ?? '').toString();
    if (_ytModeStream) return; // laporan stream ditangani listener player
    if (ev.startsWith('error') && !_ytModeNative) {
      // Embed ditolak/diblokir YouTube (mis. error 152): coba stream
      // langsung dulu; bila stream juga gagal untuk video ini, turun
      // ke halaman native di WebView yang sama supaya tetap bisa
      // ditonton & tersinkron, bukan berhenti di kartu error.
      if (_streamGagalVideoId != _videoIdYt && !_ytModeStream) {
        _muatYtStream(_videoIdYt, _ytPos);
        return;
      }
      _streamErrorTerakhir = 'embed ditolak -> halaman native';
      _toastDi(context, 'Embed ditolak, pakai halaman YouTube');
      _ytModeNative = true;
      _sudahSeekAwal = false;
      _seekAwal = _ytPos;
      final w = _web;
      if (w != null) {
        w.loadRequest(
            Uri.parse('https://m.youtube.com/watch?v=$_videoIdYt'));
      } else if (mounted) {
        setState(() => _gagalMuatWeb = true);
      }
      return;
    }
    if (ev.startsWith('error')) {
      if (mounted) setState(() => _gagalMuatWeb = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _puterDb = m['playing'] == true;
      _bufferingDb = m['buffering'] == true;
      _posisiDb = (m['position'] as num?)?.toDouble() ?? _posisiDb;
      putar = _puterDb;
      _ytMain = _puterDb;
      _ytBuffer = _bufferingDb;
      _ytSiap = true;
      _ytPos = _posisiDb;
      _ytIklan = m['ad'] == true;
      final durM = (m['duration'] as num?)?.toDouble() ?? 0;
      if (durM > 0) _ytDur = durM;
      final rateM = (m['rate'] as num?)?.toDouble();
      if (rateM != null && rateM > 0) _ytRate = rateM;
      final volM = (m['volume'] as num?)?.toInt();
      if (volM != null) _ytVolLokal = volM;
      _ytBisu = m['muted'] == true;
      final qs = m['qualities'];
      if (qs is List) {
        // Ala ManifestoQuality Rave: menu kualitas selalu
        // menurun dari kualitas tertinggi; kunci yang tidak
        // dikenal diletakkan paling akhir apa adanya.
        final mentah = qs.map((e) => e.toString()).toList();
        mentah.sort((a, b) {
          final ia = _daftarKualitasYt.indexOf(a);
          final ib = _daftarKualitasYt.indexOf(b);
          final ka = ia < 0 ? _daftarKualitasYt.length : ia;
          final kb = ib < 0 ? _daftarKualitasYt.length : ib;
          return ka.compareTo(kb);
        });
        _ytKualitasTersedia = mentah;
      }
      final qAktif = (m['quality'] ?? '').toString();
      if (qAktif.isNotEmpty) _ytKualitasAktif = qAktif;
    });
    if (ev == 'ready') {
      if (_gagalMuatWeb) setState(() => _gagalMuatWeb = false);
      if (_ytKualitasDipilih.isNotEmpty) {
        _kontrol('quality', _kodeKualitasYt(_ytKualitasDipilih).toDouble());
      }
      _kontrol('rate', _ytRate > 0 ? _ytRate : 1.0);
      _kontrol('volume', volume);
      if (!_sudahSeekAwal && _seekAwal > 0) {
        _sudahSeekAwal = true;
        _kontrol('seek', _seekAwal);
      }
    }
    if (DateTime.now().isBefore(_remoteSampai)) return;
    if (_ytModeNative) {
      final tj = (m['title'] ?? '').toString();
      if (tj.isNotEmpty) _perbaruiJudulDariHalaman(tj);
    }
    _kirimStatusYt(
        paksa: ev == 'state1' || ev == 'state2' || ev == 'state3');
  }

  void _terimaStatus(Map<String, dynamic> d) {
    final oleh = (d['updatedBy'] ?? '').toString();
    if (oleh.isNotEmpty && oleh == _uid) return; // gema perubahan sendiri
    final urlBaru = (d['videoUrl'] ?? '').toString();
    final main = d['isPlaying'] == true;
    final buf = d['isBuffering'] == true;
    final pos = (d['positionSeconds'] as num?)?.toDouble() ?? 0;
    if (!mounted) return;
    setState(() {
      _bufferingDb = buf;
      _puterDb = main;
      _posisiDb = pos;
      putar = main;
    });
    // Adopsi video dari pasangan bila mode lokal belum cocok: ruang
    // dibuka kosong, atau pasangan pindah platform (YouTube <-> Netflix).
    final platStatus = (d['platform'] ?? '').toString();
    final mediaStatus = (d['mediaId'] ?? d['videoId'] ?? '').toString();
    if (mediaStatus.isNotEmpty && platStatus == 'netflix' && !_modeNf) {
      _adopsiVideoStatus(d, 'netflix', mediaStatus, pos);
      return;
    }
    if (mediaStatus.isNotEmpty && platStatus == 'youtube' && !_modeYt) {
      _adopsiVideoStatus(d, 'youtube', mediaStatus, pos);
      return;
    }
    if (_modeYt) {
      _terimaStatusYt(d, main, buf, pos);
      return;
    }
    if (_modeNf) {
      _terimaStatusNf(d, main, buf, pos);
      return;
    }
    if (browserAktif && _web != null) {
      if (urlBaru.isNotEmpty && urlBaru != _urlWeb) {
        _urlWeb = urlBaru;
        _bersihkanObrolan();
        _web!.loadRequest(Uri.parse(urlBaru));
      } else {
        if (main) {
          _kontrol('play');
        } else {
          _kontrol('pause');
        }
        _kompensasiPosisi(pos, d['updatedAt']);
      }
    } else if (!browserAktif) {
      if ((pos - posisi).abs() > 2) {
        setState(() => posisi = pos.round());
      }
    }
  }

  void _kirimStatus({bool paksa = false}) {
    if (_modeYt || _modeNf) {
      _kirimStatusYt(paksa: paksa);
      return;
    }
    final ref = _refRuang;
    if (ref == null) return;
    final kini = DateTime.now();
    if (!paksa && kini.difference(_terakhirKirim).inMilliseconds < 1000) {
      return;
    }
    _terakhirKirim = kini;
    ref.update({
      'platform': _platId,
      'videoUrl': _urlWeb.isNotEmpty ? _urlWeb : (video?.link ?? ''),
      'title':
          _judulHalaman.isNotEmpty ? _judulHalaman : (video?.judul ?? ''),
      'isPlaying': browserAktif ? _puterDb : putar,
      'isBuffering': _bufferingDb,
      'positionSeconds': browserAktif ? _posisiDb : posisi.toDouble(),
      'updatedAt': ServerValue.timestamp,
      'updatedBy': _uid,
    }).catchError((_) => null);
  }

  void _mulaiSinkron() {
    if (Firebase.apps.isEmpty) return;
    try {
      final ref = FirebaseDatabase.instance.ref('watch_rooms/$_roomAktif');
      _refRuang = ref;
      final rid = _roomAktif;
      _langgananRuang?.cancel();
      _langgananRuang = ref.onValue.listen((ev) {
        if (rid != _roomAktif) return;
        final v = ev.snapshot.value;
        if (v is Map) {
          _terimaStatus(v.map((k, val) => MapEntry(k.toString(), val)));
        }
      }, onError: (_) {});
      _langgananChat?.cancel();
      _langgananChat =
          ref.child('messages').orderByChild('timestamp').onValue.listen(
        (ev) {
          if (rid != _roomAktif || !mounted) return;
          final v = ev.snapshot.value;
          final dariServer = <Map<String, dynamic>>[];
          if (v is Map) {
            v.forEach((k, val) {
              if (val is Map) {
                dariServer.add({
                  'aku': val['senderId']?.toString() == _uid,
                  'teks': (val['text'] ?? '').toString(),
                  'reaksi': '',
                  'gambar': '',
                  'ts': (val['timestamp'] as num?)?.toInt() ?? 0,
                });
              }
            });
          }
          dariServer.sort(
              (a, b) => (a['ts'] as int).compareTo(b['ts'] as int));
          final gambarLokal = pesan
              .where((m) => (m['gambar'] ?? '').toString().isNotEmpty)
              .toList();
          setState(() => pesan = [...dariServer, ...gambarLokal]);
          if ((_modeYt || _modeNf) && !_chatTerbuka && !_panelChatBuka) {
            final baru = dariServer
                .where((m) =>
                    m['aku'] != true && (m['ts'] as int) > _tandaBacaTs)
                .length;
            if (baru != _belumDibaca && mounted) {
              setState(() => _belumDibaca = baru);
            }
          }
          _scrollBawah();
        },
        onError: (_) {},
      );
    } catch (_) {}
    _pasangKehadiran();
  }

  void _pasangDelegateRuang(WebViewController c) {
    c.setNavigationDelegate(NavigationDelegate(
      onNavigationRequest: (req) => _bolehNavigasi(req.url)
          ? NavigationDecision.navigate
          : NavigationDecision.prevent,
      onProgress: (prog) {
        if (mounted) setState(() => _webMuat = prog);
      },
      onWebResourceError: (e) {
        if (!mounted) return;
        if (e.isForMainFrame == true && _modeYt) {
          setState(() => _gagalMuatWeb = true);
        } else if (_modeNf && _urlWeb.contains('/watch/')) {
          setState(() => _gagalNf = true);
        }
      },
      onPageStarted: (u) {
        if (!_modeYt || _ytModeNative) _urlWeb = u;
        if (mounted) {
          setState(() {
            _webMuat = 10;
            if (_modeYt) _gagalMuatWeb = false;
          });
        }
      },
      onPageFinished: (u) async {
        if (!_modeYt || _ytModeNative) _urlWeb = u;
        if (_modeNf && u.contains('/login')) {
          if (mounted) setState(() => _gagalNf = true);
        } else if (_gagalNf && mounted) {
          setState(() => _gagalNf = false);
        }
        if (mounted) setState(() => _webMuat = 100);
        if ((!_modeYt || _ytModeNative) &&
            !(_platId == 'netflix' && u.contains('/login'))) {
          await c.runJavaScript(_jsSinkron);
        }
        if (_modeYt && _ytModeNative) {
          try {
            await c.runJavaScript(_jsSembunyiAnimasiYt);
          } catch (_) {}
        }
        _izinkanCookiePihakKetiga(c);
        _flushCookie();
        try {
          final t = await c.getTitle();
          if ((!_modeYt || _ytModeNative) && t != null && t.isNotEmpty) {
            _perbaruiJudulDariHalaman(t);
          }
        } catch (_) {}
        if ((!_modeYt || _ytModeNative) && !_sudahSeekAwal) {
          _sudahSeekAwal = true;
          final sk = _seekAwal;
          if (sk > 0) {
            Future.delayed(const Duration(milliseconds: 900), () {
              if (mounted) _kontrol('seek', sk);
            });
          }
        }
        _kontrol('volume', volume);
        _kirimStatus(paksa: true);
      },
      onUrlChange: (chg) {
        _urlWeb = chg.url ?? _urlWeb;
        _kirimStatus(paksa: true);
      },
    ));
  }

  String _potongError(String t) {
    final bersih = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return bersih.length > 180 ? bersih.substring(0, 180) : bersih;
  }

  String _kunciKualitasDariTinggi(int h) {
    if (h >= 2160) return 'hd2160';
    if (h >= 1440) return 'hd1440';
    if (h >= 1080) return 'hd1080';
    if (h >= 720) return 'hd720';
    if (h >= 480) return 'large';
    if (h >= 360) return 'medium';
    if (h >= 240) return 'small';
    return 'tiny';
  }

  int _tinggiDariKunciKualitas(String q) {
    switch (q) {
      case 'hd2160':
        return 2160;
      case 'hd1440':
        return 1440;
      case 'hd1080':
        return 1080;
      case 'hd720':
        return 720;
      case 'large':
        return 480;
      case 'medium':
        return 360;
      case 'small':
        return 240;
      default:
        return 144;
    }
  }

  /// Hancurkan player stream (bila ada) dan batalkan semua listenernya.
  void _musnahkanStream() {
    for (final s in _subStream) {
      s.cancel();
    }
    _subStream.clear();
    final p = _streamPlayer;
    _streamPlayer = null;
    _streamVideoCtrl = null;
    if (p != null) {
      try {
        p.dispose().catchError((_) => null);
      } catch (_) {}
    }
  }

  /// Jalur utama YouTube ruang: stream langsung pola Rave dulu. Bila
  /// extractor gagal, _muatYtStream turun ke IFrame; bila embed
  /// ditolak, _dariYt turun lagi ke halaman native. Tidak berhenti
  /// di kartu error selama masih ada jalur yang bisa memutar.
  void _muatYtJalur(String videoId, double mulai) {
    if (videoId.isEmpty) return;
    _streamGagalVideoId = '';
    _muatYtStream(videoId, mulai);
  }

  /// Muat YouTube lewat server penyalur (pola Rave): server mengambil
  /// stream di sisinya lalu menyalurkannya ke HP lewat URL proxy
  /// bertanda tangan. Sukses -> true (pemutar siap); gagal -> false
  /// dan pemanggil lanjut ke extractor langsung.
  Future<bool> _muatYtDariServer(String videoId, double mulai, int generasi,
      {int? tinggi}) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final base = _serverUrlAktif.replaceAll(RegExp(r'/+$'), '');
      var q = '?videoId=$videoId';
      if (tinggi != null && tinggi > 0) q += '&height=$tinggi';
      final uri = Uri.parse('$base/api/resolve$q');
      final req =
          await client.getUrl(uri).timeout(const Duration(seconds: 60));
      req.headers.set('X-Ell-Token', _serverTokenAktif);
      final resp =
          await req.close().timeout(const Duration(seconds: 90));
      final body =
          await resp.transform(utf8.decoder).join().timeout(
                const Duration(seconds: 90),
              );
      if (resp.statusCode != 200) {
        _streamErrorTerakhir = _potongError('server ${resp.statusCode}: $body');
        return false;
      }
      final j = Map<String, dynamic>.from(jsonDecode(body) as Map);
      _streamErrorTerakhir = '';
      final vUrl = (j['videoUrl'] ?? '').toString();
      final aUrl = (j['audioUrl'] ?? '').toString();
      final mUrl = (j['muxedUrl'] ?? '').toString();
      if (vUrl.isEmpty && mUrl.isEmpty) {
        _streamErrorTerakhir = 'server: tidak ada URL stream';
        return false;
      }
      final title = (j['title'] ?? '').toString();
      if (title.isNotEmpty &&
          mounted &&
          generasi == _streamGenerasi &&
          _videoIdYt == videoId) {
        _perbaruiJudulDariHalaman(title);
      }
      final dur = (j['duration'] as num?)?.toDouble() ?? 0;
      if (dur > 0) _ytDur = dur;
      final hs = <int>[];
      final ql = j['qualities'];
      if (ql is List) {
        for (final e in ql) {
          if (e is num) hs.add(e.toInt());
        }
      }
      var tertinggi = 0;
      for (final h in hs) {
        if (h > tertinggi) tertinggi = h;
      }
      final hPick = (j['height'] as num?)?.toInt() ?? 0;
      final kunciSet = <String>{};
      for (final h in hs) {
        kunciSet.add(_kunciKualitasDariTinggi(h));
      }
      _ytKualitasTersedia =
          _daftarKualitasYt.where((k) => kunciSet.contains(k)).toList();
      try {
        MediaKit.ensureInitialized();
      } catch (_) {}
      _musnahkanStream();
      final player = Player();
      final vc = VideoController(player);
      _streamPlayer = player;
      _streamVideoCtrl = vc;
      _ytModeStream = true;
      _streamViaServer = true;
      _streamPernahMain = false;
      _streamCobaMuxed = false;
      _streamAudioUrl = aUrl;
      _streamMuxedUrl = mUrl;
      _ytKualitasAktif = hPick > 0
          ? _kunciKualitasDariTinggi(hPick)
          : (tertinggi > 0 ? _kunciKualitasDariTinggi(tertinggi) : '');
      _ytKualitasDipilih = _ytKualitasAktif;
      _ytIklan = false;
      _ytSiap = false;
      _ytBuffer = true;
      _streamMulaiTertunda = mulai;
      _pasangListenerStream(player);
      if (mounted) setState(() {});
      // Tanpa audio terpisah, video-only akan bisu total; pakai
      // muxed (sudah termasuk suara) bila tersedia.
      final pakaiMuxed = vUrl.isEmpty || (aUrl.isEmpty && mUrl.isNotEmpty);
      await player.open(Media(pakaiMuxed ? mUrl : vUrl), play: true);
      if (generasi != _streamGenerasi) return true;
      if (!pakaiMuxed && aUrl.isNotEmpty) {
        await player.setAudioTrack(AudioTrack.uri(aUrl));
      }
      await player.setRate(_ytRate > 0 ? _ytRate : 1.0);
      await player.setVolume(volume.clamp(0.0, 100.0));
      if (mulai > 0) {
        await player.seek(Duration(milliseconds: (mulai * 1000).round()));
      }
      if (_pemutarTersembunyi) await player.pause();
      _streamMencoba = false;
      _kirimStatusYt(paksa: true);
      return true;
    } catch (e) {
      _streamErrorTerakhir = _potongError('server: $e');
      _ytModeStream = false;
      _streamViaServer = false;
      _musnahkanStream();
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Muat YouTube lewat stream langsung: manifest dari extractor,
  /// lalu video adaptive + audio terpisah disatukan player sendiri
  /// (media_kit/mpv). Laporan sinkron memakai variabel yang sama
  /// dengan jalur IFrame (_ytPos/_ytMain/_ytBuffer/_ytDur).
  Future<void> _muatYtStream(String videoId, double mulai) async {
    if (videoId.isEmpty) return;
    final generasi = ++_streamGenerasi;
    _streamVideoIdAktif = videoId;
    _streamMencoba = true;
    _ytModeNative = false;
    _streamAudioUrl = '';
    _streamErrorTerakhir = '';
    _streamMuxedUrl = '';
    _streamCobaMuxed = false;
    _streamViaServer = false;
    _streamMulaiTertunda = mulai;
    _musnahkanStream();
    if (mounted) setState(() {});
    try {
      final p0 = await SharedPreferences.getInstance();
      _serverUrl = (p0.getString('ntn_serverUrl') ?? '').trim();
      _serverToken = (p0.getString('ntn_serverToken') ?? '').trim();
    } catch (_) {}
    if (!mounted || generasi != _streamGenerasi || _videoIdYt != videoId) {
      return;
    }
    if (_serverUrl.isNotEmpty) {
      final okServer = await _muatYtDariServer(videoId, mulai, generasi);
      if (okServer) return;
      if (!mounted || generasi != _streamGenerasi || _videoIdYt != videoId) {
        return;
      }
      // Server gagal: lanjut ke extractor langsung di bawah.
    }
    final yt = YoutubeExplode();
    try {
      StreamManifest manifest;
      try {
        manifest = await yt.videos.streams.getManifest(videoId, ytClients: [
          YoutubeApiClient.androidVr,
          YoutubeApiClient.androidSdkless,
          YoutubeApiClient.tv,
        ]);
      } catch (e) {
        _streamErrorTerakhir = _potongError('extractor: $e');
        manifest = await yt.videos.streams.getManifest(videoId);
      }
      if (!mounted || generasi != _streamGenerasi || _videoIdYt != videoId) {
        return;
      }
      try {
        final meta = await yt.videos.get(videoId);
        if (mounted &&
            generasi == _streamGenerasi &&
            _videoIdYt == videoId) {
          _perbaruiJudulDariHalaman(meta.title);
        }
      } catch (_) {}
      if (!mounted || generasi != _streamGenerasi || _videoIdYt != videoId) {
        return;
      }
      final videos = manifest.videoOnly.toList();
      final audios = manifest.audioOnly.toList();
      if (videos.isEmpty) throw StateError('tidak ada stream video');
      videos.sort((a, b) {
        final ca = a.container.name == 'mp4' ? 1 : 0;
        final cb = b.container.name == 'mp4' ? 1 : 0;
        if (ca != cb) return cb - ca;
        final ha = a.videoResolution.height;
        final hb = b.videoResolution.height;
        if (ha != hb) return hb - ha;
        return b.bitrate.compareTo(a.bitrate);
      });
      _streamVideoOnly = videos;
      if (audios.isNotEmpty) {
        _streamAudioUrl = audios.withHighestBitrate().url.toString();
      }
      if (manifest.muxed.isNotEmpty) {
        _streamMuxedUrl =
            manifest.muxed.sortByBitrate().first.url.toString();
      }
      final kunciSet = <String>{};
      for (final v in videos) {
        kunciSet.add(_kunciKualitasDariTinggi(v.videoResolution.height));
      }
      bool kunciAda(String k) => kunciSet.contains(k);
      _ytKualitasTersedia = _daftarKualitasYt.where(kunciAda).toList();
      final videoPick = videos.first;
      try {
        MediaKit.ensureInitialized();
      } catch (_) {}
      final player = Player();
      final vc = VideoController(player);
      _streamPlayer = player;
      _streamVideoCtrl = vc;
      _ytModeStream = true;
      _streamPernahMain = false;
      _ytKualitasAktif =
          _kunciKualitasDariTinggi(videoPick.videoResolution.height);
      _ytKualitasDipilih = _ytKualitasAktif;
      _ytIklan = false;
      _ytSiap = false;
      _ytBuffer = true;
      _pasangListenerStream(player);
      if (mounted) setState(() {});
      await player.open(
          Media(videoPick.url.toString(),
              httpHeaders: const {'User-Agent': _uaStreamYt}),
          play: true);
      if (generasi != _streamGenerasi) return;
      if (_streamAudioUrl.isNotEmpty) {
        await player.setAudioTrack(AudioTrack.uri(_streamAudioUrl));
      }
      await player.setRate(_ytRate > 0 ? _ytRate : 1.0);
      await player.setVolume(volume.clamp(0.0, 100.0));
      if (mulai > 0) {
        await player.seek(Duration(milliseconds: (mulai * 1000).round()));
      }
      if (_pemutarTersembunyi) await player.pause();
      _streamMencoba = false;
      _kirimStatusYt(paksa: true);
    } catch (e) {
      _streamMencoba = false;
      _streamGagalVideoId = videoId;
      _streamErrorTerakhir = _potongError('stream: $e');
      if (mounted &&
          generasi == _streamGenerasi &&
          _videoIdYt == videoId) {
        _ytModeStream = false;
        _musnahkanStream();
        _muatYtIframe(videoId, mulai);
        if (mounted) {
          _toastDi(context, 'Stream langsung gagal, pakai pemutar web');
          setState(() {});
        }
      }
    } finally {
      try {
        yt.close();
      } catch (_) {}
    }
  }

  /// Listener player stream -> variabel sinkron yang sama dengan
  /// laporan JS jalur IFrame, termasuk hormat ke _remoteSampai
  /// (perintah dari pasangan tidak dipantulkan balik).
  void _pasangListenerStream(Player player) {
    for (final s in _subStream) {
      s.cancel();
    }
    _subStream.clear();
    _subStream.add(player.stream.position.listen((d) {
      if (!mounted) return;
      _ytPos = d.inMilliseconds / 1000.0;
      if (d > Duration.zero) _streamPernahMain = true;
      final sekarang = DateTime.now();
      if (sekarang.difference(_streamUiTerakhir).inMilliseconds >= 250) {
        _streamUiTerakhir = sekarang;
        setState(() {});
      }
      if (!DateTime.now().isBefore(_remoteSampai)) {
        _kirimStatusYt();
      }
    }));
    _subStream.add(player.stream.duration.listen((d) {
      if (d.inSeconds > 0) {
        _ytDur = d.inMilliseconds / 1000.0;
        if (_streamMulaiTertunda > 0) {
          final target = _streamMulaiTertunda;
          _streamMulaiTertunda = 0;
          _sudahSeekAwal = true;
          player.seek(
              Duration(milliseconds: (target * 1000).round()));
        }
      }
    }));
    _subStream.add(player.stream.playing.listen((b) {
      if (!mounted) return;
      if (b) _streamPernahMain = true;
      if (_ytMain != b) {
        _ytMain = b;
        putar = b;
        if (b) {
          _ytSiap = true;
          if (_gagalMuatWeb) setState(() => _gagalMuatWeb = false);
        }
        if (!DateTime.now().isBefore(_remoteSampai)) {
          _kirimStatusYt(paksa: true);
        }
        if (mounted) setState(() {});
      }
    }));
    _subStream.add(player.stream.buffering.listen((b) {
      if (!mounted) return;
      if (_ytBuffer != b) {
        _ytBuffer = b;
        if (!DateTime.now().isBefore(_remoteSampai)) {
          _kirimStatusYt(paksa: true);
        }
        setState(() {});
      }
    }));
    _subStream.add(player.stream.completed.listen((b) {
      if (b && mounted) {
        _ytMain = false;
        putar = false;
        setState(() {});
        _kirimStatusYt(paksa: true);
      }
    }));
    _subStream.add(player.stream.error.listen((e) {
      if (!mounted || !_ytModeStream) return;
      _streamErrorTerakhir = _potongError('player: $e');
      if (_streamPernahMain) return;
      // Gagal sebelum sempat memutar sama sekali: coba sekali lagi
      // dengan stream muxed (satu berkas, tanpa trek audio eksternal)
      // di player yang sama; baru turun ke IFrame bila itu pun gagal.
      if (!_streamCobaMuxed && _streamMuxedUrl.isNotEmpty) {
        _streamCobaMuxed = true;
        _cobaStreamMuxed(player);
        return;
      }
      if (_streamGagalVideoId != _videoIdYt) {
        _streamGagalVideoId = _videoIdYt;
        _ytModeStream = false;
        _musnahkanStream();
        _muatYtIframe(_videoIdYt, _ytPos);
        if (mounted) setState(() {});
      }
    }));
  }

  /// Percobaan kedua mode stream: putar stream muxed (audio+video
  /// satu berkas) di player yang sama bila jalur adaptive gagal
  /// dimuat sebelum sempat memutar.
  Future<void> _cobaStreamMuxed(Player player) async {
    try {
      await player.open(
        Media(_streamMuxedUrl,
            httpHeaders: const {'User-Agent': _uaStreamYt}),
        play: true,
      );
      await player.setRate(_ytRate > 0 ? _ytRate : 1.0);
      await player.setVolume(volume.clamp(0.0, 100.0));
      if (_ytPos > 0) {
        await player.seek(
            Duration(milliseconds: (_ytPos * 1000).round()));
      }
      if (_pemutarTersembunyi) await player.pause();
    } catch (e) {
      _streamErrorTerakhir = _potongError('muxed: $e');
      if (mounted &&
          !_streamPernahMain &&
          _streamGagalVideoId != _videoIdYt) {
        _streamGagalVideoId = _videoIdYt;
        _ytModeStream = false;
        _musnahkanStream();
        _muatYtIframe(_videoIdYt, _ytPos);
        if (mounted) setState(() {});
      }
    }
  }

  /// Perintah kontrol untuk player stream (cermin __ellCtrl):
  /// play/pause/seek/rate/volume/mute/quality. cc belum didukung
  /// di mode ini (subtitle ekstrak terpisah menyusul).
  Future<void> _kontrolStream(String perintah, double detik) async {
    final p = _streamPlayer;
    if (p == null) return;
    try {
      switch (perintah) {
        case 'play':
          await p.play();
          break;
        case 'pause':
          await p.pause();
          break;
        case 'seek':
          await p.seek(
              Duration(milliseconds: (detik * 1000).round()));
          break;
        case 'rate':
          if (detik > 0) {
            _ytRate = detik;
            await p.setRate(detik);
          }
          break;
        case 'volume':
          _ytBisu = detik <= 0;
          await p.setVolume(detik.clamp(0.0, 100.0));
          break;
        case 'mute':
          _ytBisu = detik > 0;
          await p.setVolume(
              detik > 0 ? 0.0 : volume.clamp(0.0, 100.0));
          break;
        case 'quality':
          _pilihKualitasStream(detik.toInt());
          break;
        default:
          break;
      }
    } catch (_) {}
  }

  /// Ganti kualitas mode server: minta ulang ke server dengan tinggi
  /// pilihan, pertahankan posisi seperti jalur langsung.
  Future<void> _gantiKualitasViaServer(int kode) async {
    if (kode > _daftarKualitasYt.length) return;
    final target = kode <= 0
        ? 0
        : _tinggiDariKunciKualitas(_daftarKualitasYt[kode - 1]);
    final gen = ++_streamGenerasi;
    final pos = _ytPos;
    _musnahkanStream();
    _ytModeStream = false;
    _streamMencoba = true;
    _streamMulaiTertunda = pos;
    if (mounted) setState(() {});
    var ok = await _muatYtDariServer(_videoIdYt, pos, gen, tinggi: target);
    if (!ok && mounted && gen == _streamGenerasi) {
      // Percobaan pertama bisa gagal karena server baru bangun dari
      // tidur (menghabiskan waktu tunggu). Coba sekali lagi — kini
      // servernya sudah hangat — sebelum menyerah ke jalur lain.
      ok = await _muatYtDariServer(_videoIdYt, pos, gen, tinggi: target);
    }
    if (!ok && mounted && gen == _streamGenerasi) {
      _muatYtJalur(_videoIdYt, pos);
    }
  }

  /// Ganti kualitas stream: muat ulang sumber video-only pilihan
  /// sheet pada posisi/kecepatan/status putar yang sama.
  Future<void> _pilihKualitasStream(int kode) async {
    if (_streamViaServer) {
      _gantiKualitasViaServer(kode);
      return;
    }
    final p = _streamPlayer;
    if (p == null || _streamVideoOnly.isEmpty) return;
    if (kode > _daftarKualitasYt.length) return;
    dynamic pick;
    if (kode <= 0) {
      pick = _streamVideoOnly.first;
    } else {
      final target =
          _tinggiDariKunciKualitas(_daftarKualitasYt[kode - 1]);
      for (final v in _streamVideoOnly) {
        if (v.videoResolution.height == target) {
          pick = v;
          break;
        }
      }
      if (pick == null) {
        for (final v in _streamVideoOnly) {
          if (v.videoResolution.height <= target) {
            pick = v;
            break;
          }
        }
      }
      if (pick == null) pick = _streamVideoOnly.first;
    }
    final pos = _ytPos;
    final main = _ytMain;
    final rate = _ytRate > 0 ? _ytRate : 1.0;
    _streamMulaiTertunda = pos;
    try {
      await p.open(
          Media(pick.url.toString(),
              httpHeaders: const {'User-Agent': _uaStreamYt}),
          play: true);
      if (_streamAudioUrl.isNotEmpty) {
        await p.setAudioTrack(AudioTrack.uri(_streamAudioUrl));
      }
      await p.setRate(rate);
      await p.setVolume(volume.clamp(0.0, 100.0));
      if (pos > 0) {
        await p.seek(Duration(milliseconds: (pos * 1000).round()));
      }
      if (!main) await p.pause();
      _ytKualitasAktif =
          _kunciKualitasDariTinggi(pick.videoResolution.height);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  /// Muat pemutar IFrame YouTube (§5) ke controller ruang. Bila
  /// controller saat ini bukan halaman iframe, buat baru (channel
  /// SyncBridge-nya _dariYt); bila sudah iframe, muat ulang HTML-nya.
  void _muatYtIframe(String videoId, double mulai) {
    _ytModeStream = false;
    _musnahkanStream();
    _ytModeNative = false;
    _ytKualitasTersedia = const [];
    _ytKualitasAktif = '';
    final c = _web;
    final html = _htmlPlayerYtIframe(
        videoId, mulai, _pRate > 0 ? _pRate : 1.0, volume.round());
    if (c == null || !_webDipakaiYtIframe) {
      _penerusSinkronWeb = null;
      final baru = WebViewController(
        onPermissionRequest: (r) => r.grant(),
      );
      baru
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setUserAgent(_uaChromeMobile);
      _pasangDelegateRuang(baru);
      baru.addJavaScriptChannel('SyncBridge',
          onMessageReceived: (m) => _dariYt(m.message));
      try {
        final plat = baru.platform;
        if (plat is AndroidWebViewController) {
          plat.setMediaPlaybackRequiresUserGesture(false);
          _izinkanCookiePihakKetiga(baru);
        }
      } catch (_) {}
      baru.loadHtmlString(html, baseUrl: 'https://www.youtube.com');
      _web = baru;
      _webSiap = true;
      _webDipakaiYtIframe = true;
      return;
    }
    c.loadHtmlString(html, baseUrl: 'https://www.youtube.com');
  }

  void _siapkanWeb(String urlAwal) {
    final c = WebViewController(
      // DRM: izin media terproteksi (RESOURCE_PROTECTED_MEDIA_ID) langsung
      // diberikan supaya Netflix/Disney+/Prime tidak layar hitam.
      onPermissionRequest: (r) => r.grant(),
    );
    c
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setUserAgent(_uaUntukPlatform(_idDariUrl(urlAwal)));
    _pasangDelegateRuang(c);
    c.addJavaScriptChannel('SyncBridge',
        onMessageReceived: (m) => _dariJs(m.message));
    try {
      final plat = c.platform;
      if (plat is AndroidWebViewController) {
        plat.setMediaPlaybackRequiresUserGesture(false);
        _izinkanCookiePihakKetiga(c);
      }
    } catch (_) {}
    final u = urlAwal.startsWith('http') ? urlAwal : 'https://$urlAwal';
    c.loadRequest(Uri.parse(u));
    _web = c;
    _webSiap = true;
    _webDipakaiYtIframe = false;
  }

  // ------------------------------------------------------------ Suara nobar
  // Voice chat peer-to-peer (WebRTC). Sinyal offer/answer/ICE lewat
  // Realtime Database di watch_rooms/{roomId}/voice/{uid}, persis seperti
  // Rave: tekan tombol mic, suara langsung nyambung ke pasangan.
  DatabaseReference? get _refSuaraKu =>
      _refRuang == null ? null : _refRuang!.child('voice/$_uid');

  Future<void> _toggleSuara() async {
    if (_suaraAktif) {
      await _matikanSuara();
      if (mounted) _toastDi(context, 'Suara dimatikan');
    } else {
      await _hidupkanSuara();
    }
  }

  Future<void> _hidupkanSuara() async {
    if (_refRuang == null) {
      _toastDi(context, 'Sambungan ruang belum siap, coba lagi');
      return;
    }
    try {
      final izin = await Permission.microphone.request();
      if (!izin.isGranted) {
        _toastDi(context, 'Izin mikrofon diperlukan untuk suara');
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _suaraAktif = true;
      _suaraSambung = false;
      _sudahOffer = false;
      _sudahJawab = false;
      _remoteTerapkan = false;
      _antreanEs.clear();
    });
    try {
      if (!_rendererSiap) {
        await _rendererJauh.initialize();
        _rendererSiap = true;
      }
      _streamLokal = await navigator.mediaDevices.getUserMedia(
          {'audio': true, 'video': false});
      await _siapkanPcSuara();
      final refKu = _refSuaraKu;
      if (refKu != null) {
        await refKu.onDisconnect().remove();
        await refKu.child('on').set(ServerValue.timestamp);
      }
      _dengarKehadiranSuara();
      _mulaiTimerLevel();
      if (mounted) {
        setState(() {});
        HapticFeedback.lightImpact();
        SystemSound.play(SystemSoundType.click);
        _toastDi(context, 'Suara menyala, menunggu pasangan…');
      }
    } catch (_) {
      await _matikanSuara();
      if (mounted) _toastDi(context, 'Suara gagal dimulai');
    }
  }

  Future<void> _siapkanPcSuara() async {
    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    });
    _pc = pc;
    final refKu = _refSuaraKu;
    pc.onIceCandidate = (e) {
      final cand = e.candidate;
      if (refKu == null || cand == null || cand.isEmpty) return;
      refKu.child('ice').push().set({
        'candidate': cand,
        'sdpMid': e.sdpMid,
        'sdpMLineIndex': e.sdpMLineIndex,
        'from': _uid,
      }).catchError((_) => null);
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _rendererJauh.srcObject = event.streams[0];
        if (mounted) setState(() => _suaraSambung = true);
      }
    };
    final stream = _streamLokal;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        await pc.addTrack(track, stream);
      }
    }
    try {
      await Helper.setSpeakerphoneOn(true);
    } catch (_) {}
  }

  /// Terapkan deskripsi jarak jauh + kosongkan antrean ICE yang sudah datang.
  Future<void> _terapkanRemote(RTCPeerConnection pc, Object sdp,
      String tipe) async {
    await pc.setRemoteDescription(
        RTCSessionDescription(sdp.toString(), tipe));
    _remoteTerapkan = true;
    for (final cand in _antreanEs) {
      try {
        await pc.addCandidate(cand);
      } catch (_) {}
    }
    _antreanEs.clear();
  }

  void _dengarKehadiranSuara() {
    final ref = _refRuang;
    if (ref == null) return;
    _subSinyalSuara?.cancel();
    _subSinyalSuara = ref.child('voice').onValue.listen((ev) {
      if (!_suaraAktif) return;
      final v = ev.snapshot.value;
      if (v is! Map) return;
      String? partner;
      v.forEach((k, val) {
        final key = k.toString();
        if (key != _uid && val is Map && val['on'] != null) {
          partner = key;
        }
      });
      final p = partner;
      if (p != null && p != _uidPasanganSuara) {
        _uidPasanganSuara = p;
        _pasangSinyalPasangan(ref, p);
      }
    }, onError: (_) {});
  }

  void _pasangSinyalPasangan(DatabaseReference ref, String partner) {
    // Es ICE dari pasangan (diantrekan bila deskripsi belum diterapkan).
    _subEsSuara?.cancel();
    _subEsSuara =
        ref.child('voice/$partner/ice').onChildAdded.listen((ev) {
      final c = ev.snapshot.value;
      if (c is! Map || (c['from'] ?? '').toString() == _uid) return;
      final cand = (c['candidate'] ?? '').toString();
      if (cand.isEmpty) return;
      final ice = RTCIceCandidate(
        cand,
        (c['sdpMid'] ?? '').toString(),
        (c['sdpMLineIndex'] as num?)?.toInt() ?? 0,
      );
      final pc = _pc;
      if (pc == null) return;
      if (_remoteTerapkan) {
        pc.addCandidate(ice).catchError((_) => null);
      } else {
        _antreanEs.add(ice);
      }
    }, onError: (_) {});

    // Siapa yang uid-nya lebih kecil yang membuat offer (anti tabrakan).
    final sayaInisiator = _uid.compareTo(partner) < 0;
    if (sayaInisiator && !_sudahOffer) {
      _sudahOffer = true;
      _buatOfferSuara();
    }
    _subSinyalSuara?.cancel();
    _subSinyalSuara = ref.child('voice/$partner').onValue.listen((ev) async {
      final pc = _pc;
      if (!_suaraAktif || pc == null) return;
      final v = ev.snapshot.value;
      if (v is! Map) return;
      try {
        if (sayaInisiator) {
          final ans = v['answer'];
          if (ans is Map && !_sudahJawab) {
            _sudahJawab = true;
            await _terapkanRemote(
                pc, ans['sdp'] ?? '', (ans['type'] ?? 'answer').toString());
          }
        } else {
          final off = v['offer'];
          if (off is Map && !_sudahJawab) {
            _sudahJawab = true;
            await _terapkanRemote(
                pc, off['sdp'] ?? '', (off['type'] ?? 'offer').toString());
            final ans = await pc.createAnswer();
            await pc.setLocalDescription(ans);
            await _refSuaraKu?.child('answer').set({
              'type': ans.type,
              'sdp': ans.sdp,
              'from': _uid,
              'ts': ServerValue.timestamp,
            });
          }
        }
      } catch (_) {}
    }, onError: (_) {});
  }

  Future<void> _buatOfferSuara() async {
    final pc = _pc;
    if (pc == null) return;
    try {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      await _refSuaraKu?.child('offer').set({
        'type': offer.type,
        'sdp': offer.sdp,
        'from': _uid,
        'ts': ServerValue.timestamp,
      });
    } catch (_) {}
  }

  Future<void> _matikanSuara() async {
    _stopTimerLevel();
    _subSinyalSuara?.cancel();
    _subSinyalSuara = null;
    _subEsSuara?.cancel();
    _subEsSuara = null;
    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;
    try {
      final stream = _streamLokal;
      if (stream != null) {
        for (final track in stream.getTracks()) {
          await track.stop();
        }
      }
    } catch (_) {}
    _streamLokal = null;
    _rendererJauh.srcObject = null;
    _uidPasanganSuara = '';
    _sudahOffer = false;
    _sudahJawab = false;
    _remoteTerapkan = false;
    _antreanEs.clear();
    if (mounted) {
      setState(() {
        _suaraAktif = false;
        _suaraSambung = false;
      });
    }
    try {
      await _refSuaraKu?.remove();
    } catch (_) {}
  }


  // ------------------------------------------- Mode pemutar native Rave
  // YouTube & Netflix diputar di elemen <video> ASLI halaman platform
  // (web generik _siapkanWeb + _jsSinkron/__ellCtrl), overlay kontrol
  // custom melayang di atasnya. Sinkron videoId/play/pause/posisi/
  // buffering/rate lewat RTDB, sama seperti jalur Netflix sebelumnya.

  bool get _modeYt => _platId == 'youtube' && _videoIdYt.isNotEmpty;
  bool get _modeNf => _platId == 'netflix' && _videoIdNf.isNotEmpty;
  bool get _modePlayerBaru => _modeYt || _modeNf;
  String get _mediaIdPlayer => _modeYt ? _videoIdYt : _videoIdNf;
  String get _labelModePemutarYt {
    if (_ytModeStream) {
      final dasar =
          _streamViaServer ? 'Stream via server' : 'Stream langsung';
      return _streamCobaMuxed ? '$dasar (muxed)' : dasar;
    }
    if (_ytModeNative) return 'Halaman YouTube asli';
    return 'IFrame resmi';
  }
  double get _pPos => _modeYt ? _ytPos : _nfPos;
  double get _pDur => _modeYt ? _ytDur : _nfDur;
  bool get _pMain => _modeYt ? _ytMain : _nfMain;
  bool get _pBuffer => _modeYt ? _ytBuffer : _nfBuffer;
  bool get _pSiap => _webSiap;
  double get _pRate => _modeYt ? _ytRate : _nfRate;
  int get _pVol => _modeYt ? _ytVolLokal : _nfVolLokal;
  bool get _pBisu => _modeYt ? _ytBisu : _nfBisu;
  double get _pVolTerakhir => _modeYt ? _ytVolTerakhir : _nfVolTerakhir;
  String get _urlPlayer => _modeYt
      ? 'https://www.youtube.com/watch?v=$_videoIdYt'
      : (_urlWeb.isNotEmpty ? _urlWeb : (video?.link ?? ''));
  void _pPlay() {
    _kontrol('play');
  }

  void _pPause() {
    _kontrol('pause');
  }

  void _pSeek(double t) {
    _kontrol('seek', t);
  }

  void _pAturRate(double r) {
    if (_modeYt) {
      _ytRate = r;
    } else {
      _nfRate = r;
    }
    _kontrol('rate', r);
  }

  void _pAturVolume(int v) {
    if (_modeYt) {
      _ytVolLokal = v;
    } else {
      _nfVolLokal = v;
    }
    _kontrol('volume', v.toDouble());
  }

  Future<void> _wakelock(bool nyala) async {
    try {
      if (nyala) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  double _kompensasiPosisiMentah(double pos, Object? updatedAt) {
    var target = pos;
    if (updatedAt is num) {
      final delay =
          (DateTime.now().millisecondsSinceEpoch - updatedAt.toInt()) / 1000.0;
      if (delay > 0 && delay < 3600) target = pos + delay;
    }
    return target;
  }

  /// Adopsi video YouTube/Netflix dari status pasangan saat mode lokal
  /// belum cocok (ruang dibuka kosong atau pindah platform): samakan
  /// id/platform lokal, muat URL watch asli, dan seek ke posisi pasangan
  /// lewat _seekAwal begitu halaman selesai dimuat.
  void _adopsiVideoStatus(
      Map<String, dynamic> d, String plat, String mediaId, double pos) {
    final url = plat == 'netflix'
        ? 'https://www.netflix.com/watch/$mediaId'
        : 'https://www.youtube.com/watch?v=$mediaId';
    final judulStatus = (d['title'] ?? '').toString();
    setState(() {
      _platId = plat;
      browserAktif = true;
      if (plat == 'netflix') {
        _videoIdNf = mediaId;
        _videoIdYt = '';
      } else {
        _videoIdYt = mediaId;
        _videoIdNf = '';
      }
      final lama = video;
      video = _Video(
        id: mediaId,
        judul: judulStatus.isNotEmpty
            ? (plat == 'youtube' ? _judulBersihYt(judulStatus) : judulStatus)
            : _namaDariId(plat),
        platform: _namaDariId(plat),
        link: url,
        thumb: plat == 'youtube'
            ? 'https://i.ytimg.com/vi/$mediaId/hqdefault.jpg'
            : (lama?.thumb ?? ''),
      );
    });
    _bersihkanObrolan();
    _remoteSampai = DateTime.now().add(const Duration(milliseconds: 900));
    _seekAwal = _kompensasiPosisiMentah(pos, d['updatedAt']);
    _sudahSeekAwal = false;
    if (plat == 'youtube') _ytPos = _seekAwal;
    _adopsiAtauMuat(url);
    _wakelock(true);
  }

  /// Terapkan status ruang dari pasangan ke pemutar YouTube native:
  /// ganti video lewat URL watch asli, play/pause/rate lewat __ellCtrl,
  /// tahan saat pasangan buffering, dan seek hanya bila meleset > 2 detik.
  /// Selama iklan lokal (atau buffering lokal) tidak melawan posisi.
  void _terimaStatusYt(Map<String, dynamic> d, bool main, bool buf, double pos) {
    if (_web == null && !_ytModeStream) return;
    if (_ytIklan) return; // jangan lawan iklan lokal
    final sekarang = DateTime.now();
    void tandaiRemote() =>
        _remoteSampai = sekarang.add(const Duration(milliseconds: 900));
    final vidBaru = (d['videoId'] ?? d['mediaId'] ?? '').toString();
    final rateBaru = (d['playbackRate'] as num?)?.toDouble() ?? _ytRate;
    if (vidBaru.isNotEmpty && vidBaru != _videoIdYt) {
      _videoIdYt = vidBaru;
      final urlBaru = 'https://www.youtube.com/watch?v=$vidBaru';
      _urlWeb = urlBaru;
      _seekAwal = _kompensasiPosisiMentah(pos, d['updatedAt']);
      _sudahSeekAwal = false;
      tandaiRemote();
      _muatYtJalur(vidBaru, _seekAwal);
      _bersihkanObrolan();
      final v = video;
      if (v != null) {
        setState(() => video = v.salin(
            id: vidBaru,
            link: urlBaru,
            thumb: 'https://i.ytimg.com/vi/$vidBaru/hqdefault.jpg'));
      }
      return;
    }
    _partnerBuffer = buf;
    if (buf) {
      if (_ytMain && !_tahanBuffer) {
        _tahanBuffer = true;
        tandaiRemote();
        _kontrol('pause');
      }
    } else {
      if (_tahanBuffer) {
        _tahanBuffer = false;
        if (main && !_ytMain) {
          tandaiRemote();
          _kontrol('play');
        }
      } else if (main != _ytMain) {
        tandaiRemote();
        _kontrol(main ? 'play' : 'pause');
      }
    }
    if (rateBaru > 0 && (rateBaru - _ytRate).abs() > 0.01) {
      tandaiRemote();
      _ytRate = rateBaru;
      _kontrol('rate', rateBaru);
    }
    if (!buf && !_ytBuffer) {
      final target = _kompensasiPosisiMentah(pos, d['updatedAt']);
      if ((_ytPos - target).abs() > 2) {
        tandaiRemote();
        _kontrol('seek', target);
      }
    }
  }

  /// Status ruang dari pasangan untuk Netflix: kontrol lewat elemen
  /// <video> (play/pause/seek/rate), tahan saat buffering, seek bila
  /// meleset > 2 detik, semua ditandai remote agar tidak loop.
  void _terimaStatusNf(
      Map<String, dynamic> d, bool main, bool buf, double pos) {
    if (_web == null) return;
    final sekarang = DateTime.now();
    void tandaiRemote() =>
        _remoteSampai = sekarang.add(const Duration(milliseconds: 900));
    final midBaru = (d['mediaId'] ?? d['videoId'] ?? '').toString();
    final rateBaru = (d['playbackRate'] as num?)?.toDouble() ?? _nfRate;
    if (midBaru.isNotEmpty && midBaru != _videoIdNf) {
      _videoIdNf = midBaru;
      final urlBaru = 'https://www.netflix.com/watch/$midBaru';
      _urlWeb = urlBaru;
      _seekAwal = _kompensasiPosisiMentah(pos, d['updatedAt']);
      _sudahSeekAwal = false;
      tandaiRemote();
      _web!.loadRequest(Uri.parse(urlBaru));
      _bersihkanObrolan();
      final v = video;
      if (v != null) {
        setState(() => video = v.salin(id: midBaru, link: urlBaru));
      }
      return;
    }
    _partnerBuffer = buf;
    if (buf) {
      if (_nfMain && !_tahanBuffer) {
        _tahanBuffer = true;
        tandaiRemote();
        _kontrol('pause');
      }
    } else {
      if (_tahanBuffer) {
        _tahanBuffer = false;
        if (main && !_nfMain) {
          tandaiRemote();
          _kontrol('play');
        }
      } else if (main != _nfMain) {
        tandaiRemote();
        _kontrol(main ? 'play' : 'pause');
      }
    }
    if (rateBaru > 0 && (rateBaru - _nfRate).abs() > 0.01) {
      tandaiRemote();
      _nfRate = rateBaru;
      _kontrol('rate', rateBaru);
    }
    if (!buf && !_nfBuffer) {
      final target = _kompensasiPosisiMentah(pos, d['updatedAt']);
      if ((_nfPos - target).abs() > 2) {
        tandaiRemote();
        _kontrol('seek', target);
      }
    }
  }

  void _kirimStatusYt({bool paksa = false}) {
    if (!_modePlayerBaru || _tahanBuffer) return;
    final ref = _refRuang;
    if (ref == null) return;
    final kini = DateTime.now();
    if (!paksa && kini.difference(_terakhirKirim).inMilliseconds < 1000) {
      return;
    }
    _terakhirKirim = kini;
    ref.update({
      'platform': _platId,
      'videoId': _mediaIdPlayer,
      'mediaId': _mediaIdPlayer,
      'videoUrl': _urlPlayer,
      'title': video?.judul ?? '',
      'isPlaying': _pMain,
      'isBuffering': _pBuffer,
      'positionSeconds': _pPos,
      'playbackRate': _pRate,
      'active': true,
      'updatedAt': ServerValue.timestamp,
      'updatedBy': _uid,
    }).catchError((_) => null);
    if (_mediaIdPlayer.isNotEmpty &&
        kini.difference(_terakhirHistori).inSeconds >= 15) {
      _terakhirHistori = kini;
      try {
        FirebaseDatabase.instance
            .ref('watch_history/$_roomAktif/$_mediaIdPlayer')
            .update({
          'title': video?.judul ?? '',
          'videoUrl': _urlPlayer,
          'lastPosition': _pPos,
          'timestamp': ServerValue.timestamp,
        }).catchError((_) => null);
      } catch (_) {}
    }
  }

  /// Kehadiran di ruang: node participants/{uid} dengan onDisconnect,
  /// supaya status ruang bisa dibaca banner dan jumlah peserta nyata.
  void _pasangKehadiran() {
    final ref = _refRuang;
    if (ref == null || _uid.isEmpty) return;
    if (_kehadiranRoom != _roomAktif) {
      _kehadiranRoom = _roomAktif;
      try {
        final saya = ref.child('participants/$_uid');
        saya.onDisconnect().remove();
        saya.set(ServerValue.timestamp).catchError((_) => null);
      } catch (_) {}
      _subPeserta?.cancel();
      _subPeserta = ref.child('participants').onValue.listen((ev) {
        final v = ev.snapshot.value;
        final n = v is Map ? v.length : 0;
        if (mounted && n != _jumlahPeserta) {
          setState(() => _jumlahPeserta = n);
        }
      }, onError: (_) {});
    }
    try {
      ref.update({'active': true}).catchError((_) => null);
    } catch (_) {}
  }

  Future<void> _lepasKehadiran() async {
    try {
      final ref = _refRuang;
      if (ref == null || _uid.isEmpty) return;
      await ref.child('participants/$_uid').remove();
      final snap = await ref.child('participants').get();
      final v = snap.value;
      if (v == null || (v is Map && v.isEmpty)) {
        await ref.update({'active': false});
      }
    } catch (_) {}
  }

  void _tampilOverlayYt() {
    if (!mounted) return;
    setState(() => _overlayTampil = true);
    _timerOverlay?.cancel();
    _timerOverlay = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _overlayTampil = false);
    });
  }

  void _ketukPlayer() {
    if (_overlayTampil) {
      _timerOverlay?.cancel();
      if (mounted) setState(() => _overlayTampil = false);
    } else {
      _tampilOverlayYt();
    }
  }

  void _lompatYt(int dt) {
    var target = _pPos + dt;
    if (target < 0) target = 0;
    if (_pDur > 0 && target > _pDur) target = _pDur;
    _pSeek(target);
    if (mounted) {
      setState(() => _labelGeser = dt < 0 ? '-10 dtk' : '+10 dtk');
    }
    _timerLabel?.cancel();
    _timerLabel = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _labelGeser = '');
    });
    _kirimStatusYt(paksa: true);
    _tampilOverlayYt();
  }

  void _toggleMainYt() {
    if (_pMain) {
      _pPause();
    } else {
      _tahanBuffer = false;
      _pPlay();
    }
    _kirimStatusYt(paksa: true);
    _tampilOverlayYt();
  }

  Future<void> _aturLayarPenuh(bool penuh) async {
    if (mounted) setState(() => _layarPenuh = penuh);
    try {
      if (penuh) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
            overlays: SystemUiOverlay.values);
      }
    } catch (_) {}
    if (penuh) _tampilOverlayYt();
  }

  String _teksRate(double r) =>
      r == r.roundToDouble() ? '${r.toInt()}x' : '${r}x';

  String _fmtYt(double detik) {
    var d = detik.round();
    if (d < 0) d = 0;
    final h = d ~/ 3600;
    final m = (d % 3600) ~/ 60;
    final s = d % 60;
    String dua(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${dua(m)}:${dua(s)}' : '${dua(m)}:${dua(s)}';
  }

  Widget _ikonOverlayYt(IconData ikon, double ukuran, VoidCallback onTap,
          {double diameter = 0}) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: diameter > 0 ? diameter : null,
          height: diameter > 0 ? diameter : null,
          alignment: diameter > 0 ? Alignment.center : null,
          padding: const EdgeInsets.all(8),
          decoration: diameter > 0
              ? BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                )
              : null,
          child: Icon(ikon, color: Colors.white, size: ukuran),
        ),
      );

  Widget _seekbarYt() {
    final posTampil = _geserPos ?? _pPos;
    return SizedBox(
      height: 18,
      child: LayoutBuilder(builder: (c, cons) {
        final w = cons.maxWidth;
        final p = _pDur > 0 ? (posTampil / _pDur).clamp(0.0, 1.0) : 0.0;
        void geserKe(double dx) {
          if (_pDur <= 0) return;
          final baru = (dx / w).clamp(0.0, 1.0) * _pDur;
          if (mounted) setState(() => _geserPos = baru);
        }

        void lepas() {
          final target = _geserPos;
          if (target != null) {
            _pSeek(target);
            _kirimStatusYt(paksa: true);
          }
          if (mounted) setState(() => _geserPos = null);
          _tampilOverlayYt();
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => geserKe(d.localPosition.dx),
          onHorizontalDragEnd: (_) => lepas(),
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              top: 7.5,
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 7.5,
              child: Container(
                width: w * p,
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Positioned(
              left: (w * p).clamp(0.0, w) - 5,
              top: 4,
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }

  /// Pil kaca kecil untuk kontrol pojok pemutar (acuan 2A/3A).
  Widget _pilKontrol(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: child,
      );

  void _toggleBisuVideo() {
    if (_pBisu) {
      _kontrol('mute', 0);
      if (_modeYt) {
        if (_ytVolTerakhir <= 0) _ytVolTerakhir = 80;
        _kontrol('volume', _ytVolTerakhir);
      } else {
        if (_nfVolTerakhir <= 0) _nfVolTerakhir = 80;
        _kontrol('volume', _nfVolTerakhir);
      }
    } else {
      _kontrol('mute', 1);
    }
    _tampilOverlayYt();
  }

  /// Pil kiri atas: kecepatan, suka, berikutnya, speaker video,
  /// + mic obrolan saat layar penuh.
  Widget _pilKiriAtas(bool penuh) => _pilKontrol(
        Row(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: _popupSettingTerpadu,
            child: Text(_teksRate(_pRate),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _sukaToggle,
            child: Icon(
              disukai ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: disukai ? _rose : Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _gantiVideo,
            child: const Icon(Icons.skip_next_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _toggleBisuVideo,
            child: Icon(
              _pBisu ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          if (penuh) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _toggleSuara,
              child: Icon(
                _suaraAktif ? Icons.mic_rounded : Icons.mic_off_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ]),
      );

  /// Pil kanan atas: laporkan (ke halaman resmi YouTube) + pengaturan.
  Widget _pilKananAtas() => _pilKontrol(
        Row(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: _laporkanVideo,
            child: const Icon(Icons.flag_outlined,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _popupSettingTerpadu,
            child: const Icon(Icons.settings_rounded,
                color: Colors.white, size: 20),
          ),
        ]),
      );

  Future<void> _laporkanVideo() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Laporkan video', style: _gaya(16, FontWeight.w700)),
        content: Text(
            'Laporan dikirim lewat halaman resmi YouTube. Video akan dibuka di browser.',
            style: _gaya(13, FontWeight.w400, _variant)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text('Batal',
                  style: _gaya(14, FontWeight.w600, _variant))),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              final u = _urlPlayer;
              if (u.isNotEmpty) _bukaDiBrowser(context, u);
            },
            child: const Text('Buka di YouTube'),
          ),
        ],
      ),
    );
    _tampilOverlayYt();
  }

  /// Pil bawah membulat penuh: avatar thumbnail, judul + channel,
  /// waktu berjalan, seekbar, durasi, tombol layar penuh (acuan 2A).
  Widget _pilBawahVideo(bool penuh) {
    final judul = video?.judul ?? '';
    final sub = _modeYt
        ? '${_ytAuthor.isNotEmpty ? _ytAuthor : 'YouTube'} di YouTube'
        : 'Netflix';
    final thumb = _thumbVideoIni() ?? '';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(children: [
        ClipOval(
          child: SizedBox(
            width: 30,
            height: 30,
            child: thumb.isNotEmpty
                ? Image.network(thumb,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 18))
                : const Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 18),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 10)),
              ]),
        ),
        const SizedBox(width: 6),
        Text(_fmtYt(_geserPos ?? _pPos),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 6),
        Expanded(child: _seekbarYt()),
        const SizedBox(width: 6),
        Text(_fmtYt(_pDur),
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _aturLayarPenuh(!penuh),
          child: Icon(
            penuh ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
      ]),
    );
  }

  Widget _overlayPlayerYt(bool penuh) {
    final tampilkanPill = _kontrolDiAtasVideo || penuh;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _ketukPlayer,
        child: Container(
          color: Colors.black.withValues(alpha: 0.45),
          child: Stack(children: [
            Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _ikonOverlayYt(Icons.replay_10, 36, () => _lompatYt(-10),
                    diameter: 52),
                const SizedBox(width: 36),
                _ikonOverlayYt(
                  _pMain ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  52,
                  _toggleMainYt,
                  diameter: 76,
                ),
                const SizedBox(width: 36),
                _ikonOverlayYt(Icons.forward_10, 36, () => _lompatYt(10),
                    diameter: 52),
              ]),
            ),
            if (tampilkanPill) ...[
              Positioned(left: 10, top: 10, child: _pilKiriAtas(penuh)),
              Positioned(right: 10, top: 10, child: _pilKananAtas()),
              Positioned(
                  left: 0, right: 0, bottom: 8, child: _pilBawahVideo(penuh)),
            ],
          ]),
        ),
      ),
    );
  }

  /// Bar kontrol alternatif bila _kontrolDiAtasVideo false:
  /// pil-pil yang sama dipindah ke bawah video (cadangan kebijakan toko).
  Widget _barKontrolBawah() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            _pilKiriAtas(false),
            const Spacer(),
            _pilKananAtas(),
          ]),
          const SizedBox(height: 8),
          _pilBawahVideo(false),
        ]),
      );


  void _aturSembunyiPemutar(bool sembunyi) {
    if (mounted) setState(() => _pemutarTersembunyi = sembunyi);
    if (sembunyi) {
      _pPause();
      _kirimStatusYt(paksa: true);
    }
  }

  void _pilihSubtitle(String pilihan) {
    if (mounted) setState(() => _ccPilihan = pilihan);
    _kontrol('cc', pilihan == 'off' ? 0 : 1);
  }

  /// Menu Pengaturan ala acuan: satu sheet gelap kaca dengan baris-baris
  /// yang membuka halaman anak di sheet yang sama (kecepatan, kualitas,
  /// subtitle, detail). Audio hanya label nonaktif karena API resmi
  /// pemutar tidak bisa mengaturnya.
  /// Atur server penyalur: URL server + token. URL kosong = mati
  /// (kembali ke extractor langsung dari HP).
  Future<void> _dialogServerStream() async {
    final urlCtrl = TextEditingController(text: _serverUrl);
    final tokenCtrl = TextEditingController(
        text: _serverToken.isNotEmpty ? _serverToken : _serverTokenBawaan);
    final ctx = context;
    await showDialog<void>(
      context: ctx,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF12121E),
        title: Text('Server stream', style: _gaya(16, FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: urlCtrl,
            style: _gaya(14, FontWeight.w400),
            decoration: const InputDecoration(
              labelText: 'URL server',
              hintText: 'https://web-service-kamu.onrender.com',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: tokenCtrl,
            style: _gaya(14, FontWeight.w400),
            decoration: const InputDecoration(
              labelText: 'Token',
              hintText: _serverTokenBawaan,
            ),
          ),
          const SizedBox(height: 12),
          Text(
              'Kosongkan URL = pakai server bawaan Ell & Ubill. Token harus sama dengan ELL_TOKEN di server.',
              style: _gaya(12, FontWeight.w400, _variant)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              var u = urlCtrl.text.trim();
              while (u.endsWith('/')) {
                u = u.substring(0, u.length - 1);
              }
              if (u.isNotEmpty && !u.startsWith('http')) u = 'https://$u';
              final t = tokenCtrl.text.trim();
              try {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('ntn_serverUrl', u);
                await prefs.setString('ntn_serverToken', t);
              } catch (_) {}
              if (ctx.mounted) {
                setState(() {
                  _serverUrl = u;
                  _serverToken = t;
                });
              }
              if (c.mounted) Navigator.pop(c);
              if (_modeYt && _videoIdYt.isNotEmpty) {
                _muatYtJalur(_videoIdYt, _ytPos);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    urlCtrl.dispose();
    tokenCtrl.dispose();
  }

  Future<void> _popupSettingTerpadu() async {
    final rateHolder = [_pRate];
    final halamanHolder = ['utama'];
    final daftarRate = const [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(
        builder: (c2, setSheet) {
          final halaman = halamanHolder[0];
          Widget kepalaSub(String judul) => Row(children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                      minWidth: 32, minHeight: 32),
                  onPressed: () =>
                      setSheet(() => halamanHolder[0] = 'utama'),
                  icon: const Icon(Icons.chevron_left_rounded,
                      color: Colors.white),
                ),
                Text(judul, style: _gaya(15, FontWeight.w700)),
              ]);
          Widget baris(IconData ikon, String nama, String nilai,
                  VoidCallback? onTap) =>
              InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 48,
                  child: Row(children: [
                    Icon(ikon,
                        color: onTap == null
                            ? Colors.white38
                            : Colors.white70,
                        size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Text(nama,
                            style: TextStyle(
                                color: onTap == null
                                    ? Colors.white38
                                    : Colors.white,
                                fontSize: 14))),
                    Text(nilai,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 13)),
                    const SizedBox(width: 6),
                    Icon(
                        onTap == null
                            ? Icons.lock_outline_rounded
                            : Icons.chevron_right_rounded,
                        color: Colors.white38,
                        size: 18),
                  ]),
                ),
              );
          Widget isi;
          if (halaman == 'kecepatan') {
            isi = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kepalaSub('Kecepatan pemutaran'),
                  const SizedBox(height: 8),
                  Row(children: [
                    Text(_teksRate(rateHolder[0]),
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Slider(
                        value: rateHolder[0].clamp(0.5, 2.0),
                        min: 0.5,
                        max: 2.0,
                        divisions: 6,
                        activeColor: Colors.white,
                        thumbColor: Colors.white,
                        inactiveColor: Colors.white24,
                        onChanged: (v) =>
                            setSheet(() => rateHolder[0] = v),
                        onChangeEnd: (v) {
                          _pAturRate(v);
                          _kirimStatusYt(paksa: true);
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final r in daftarRate)
                      ChoiceChip(
                        label: Text(_teksRate(r)),
                        selected: rateHolder[0] == r,
                        onSelected: (_) {
                          setSheet(() => rateHolder[0] = r);
                          _pAturRate(r);
                          _kirimStatusYt(paksa: true);
                        },
                      ),
                  ]),
                ]);
          } else if (halaman == 'kualitas') {
            isi = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kepalaSub('Kualitas video'),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ChoiceChip(
                      label: const Text('Otomatis'),
                      selected: _ytKualitasDipilih.isEmpty,
                      onSelected: (_) {
                        setSheet(() => _ytKualitasDipilih = '');
                        _kontrol('quality', 0);
                      },
                    ),
                    for (final q in _ytKualitasTersedia)
                      ChoiceChip(
                        label: Text(_labelKualitasYt(q)),
                        selected: _ytKualitasDipilih == q,
                        onSelected: (_) {
                          setSheet(() => _ytKualitasDipilih = q);
                          _kontrol(
                              'quality', _kodeKualitasYt(q).toDouble());
                        },
                      ),
                  ]),
                  if (_ytKualitasAktif.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                        'Sedang diputar: ${_labelKualitasYt(_ytKualitasAktif)}',
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12)),
                  ],
                ]);
          } else if (halaman == 'subtitle') {
            isi = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kepalaSub('Subtitle'),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final opsi in const [
                      ('off', 'Nonaktif'),
                      ('id', 'Indonesia'),
                      ('en', 'English'),
                    ])
                      ChoiceChip(
                        label: Text(opsi.$2),
                        selected: _ccPilihan == opsi.$1,
                        onSelected: (_) {
                          setSheet(() {});
                          _pilihSubtitle(opsi.$1);
                        },
                      ),
                  ]),
                ]);
          } else if (halaman == 'detail') {
            final thumb = _thumbVideoIni() ?? '';
            final sub = _modeYt
                ? (_ytAuthor.isNotEmpty ? _ytAuthor : 'YouTube')
                : 'Netflix';
            isi = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kepalaSub('Detail video'),
                  const SizedBox(height: 10),
                  if (thumb.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(thumb,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink()),
                    ),
                  const SizedBox(height: 12),
                  Text(video?.judul ?? '',
                      style: _gaya(15, FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('$sub • ${_fmtYt(_pDur)}',
                      style: _gaya(12, FontWeight.w400, _variant)),
                  if (_modeYt) ...[
                    const SizedBox(height: 6),
                    Text('Mode pemutar: $_labelModePemutarYt',
                        style: _gaya(12, FontWeight.w400, _variant)),
                    if (_streamErrorTerakhir.isNotEmpty)
                      Text('Error terakhir: $_streamErrorTerakhir',
                          style: _gaya(12, FontWeight.w400, _amber)),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    OutlinedButton(
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: _urlPlayer));
                        _toastDi(context, 'Link disalin');
                      },
                      child: const Text('Salin link'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        final u = _urlPlayer;
                        if (u.isNotEmpty) _bukaDiBrowser(context, u);
                      },
                      child: Text(
                          _modeYt ? 'Buka di YouTube' : 'Buka di Netflix'),
                    ),
                  ]),
                ]);
          } else {
            isi = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pengaturan', style: _gaya(16, FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (_modeYt) ...[
                    Text(
                        'Mode: $_labelModePemutarYt • Kualitas: ${_ytKualitasAktif.isNotEmpty ? _labelKualitasYt(_ytKualitasAktif) : 'Otomatis'}',
                        style: _gaya(12, FontWeight.w600, _variant)),
                    if (_streamErrorTerakhir.isNotEmpty)
                      Text('Error terakhir: $_streamErrorTerakhir',
                          style: _gaya(12, FontWeight.w400, _amber)),
                    const SizedBox(height: 10),
                  ],
                  baris(Icons.dns_rounded, 'Server stream',
                      _serverUrl.isEmpty ? 'Mati' : 'Aktif',
                      () => _dialogServerStream()),
                  SizedBox(
                    height: 48,
                    child: Row(children: [
                      const Icon(Icons.visibility_off_outlined,
                          color: Colors.white70, size: 22),
                      const SizedBox(width: 14),
                      const Expanded(
                          child: Text('Sembunyikan pemutar',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 14))),
                      _sakelarKecil(_pemutarTersembunyi, (v) {
                        setSheet(() {});
                        _aturSembunyiPemutar(v);
                      }),
                    ]),
                  ),
                  baris(Icons.info_outline, 'Detail video', '',
                      () => setSheet(() => halamanHolder[0] = 'detail')),
                  baris(
                      Icons.speed_rounded,
                      'Kecepatan pemutaran',
                      _teksRate(rateHolder[0]),
                      () => setSheet(() => halamanHolder[0] = 'kecepatan')),
                  if (_modeYt)
                    baris(
                        Icons.high_quality,
                        'Kualitas video',
                        _ytKualitasDipilih.isEmpty
                            ? 'Otomatis'
                            : _labelKualitasYt(_ytKualitasDipilih),
                        () => setSheet(
                            () => halamanHolder[0] = 'kualitas'))
                  else
                    baris(Icons.high_quality, 'Kualitas video', 'Otomatis',
                        null),
                  baris(Icons.music_note_rounded, 'Audio', 'Otomatis', null),
                  baris(
                      Icons.subtitles,
                      'Subtitle',
                      _ccPilihan == 'off'
                          ? 'Nonaktif'
                          : _ccPilihan == 'id'
                              ? 'Indonesia'
                              : 'English',
                      () => setSheet(() => halamanHolder[0] = 'subtitle')),
                ]);
          }
          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0F0F19).withValues(alpha: 0.92),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                  top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12))),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                          child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      )),
                      const SizedBox(height: 12),
                      isi,
                    ]),
              ),
            ),
          );
        },
      ),
    );
    _tampilOverlayYt();
  }


  Future<void> _popupSettingNf() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c2, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kecepatan putar', style: _gaya(15, FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final r in const [0.5, 1.0, 1.25, 1.5, 2.0])
                      ChoiceChip(
                        label: Text(_teksRate(r)),
                        selected: _nfRate == r,
                        onSelected: (_) {
                          setSheet(() => _nfRate = r);
                          _pAturRate(r);
                          _kirimStatusYt(paksa: true);
                        },
                      ),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                        child: Text('Subtitle / CC',
                            style: _gaya(14, FontWeight.w600))),
                    _sakelarKecil(_ccNyala, (v) {
                      setSheet(() => _ccNyala = v);
                      _kontrol('cc', v ? 1 : 0);
                    }),
                  ]),
                ]),
          ),
        ),
      ),
    );
    _tampilOverlayYt();
  }

  Future<void> _tampilkanUlangMedia() async {
    if (mounted) {
      setState(() {
        _gagalMuatWeb = false;
        _gagalNf = false;
      });
    }
    if (_modeYt && _videoIdYt.isNotEmpty) {
      _seekAwal = _pPos;
      _sudahSeekAwal = false;
      if (_ytModeNative) {
        final w2 = _web;
        if (w2 != null) {
          w2.loadRequest(
              Uri.parse('https://m.youtube.com/watch?v=$_videoIdYt'));
        } else {
          _muatYtJalur(_videoIdYt, _seekAwal);
        }
      } else {
        _muatYtJalur(_videoIdYt, _seekAwal);
      }
      return;
    }
    final w = _web;
    final u = _urlPlayer;
    if (w == null) {
      if (u.isNotEmpty) _siapkanWeb(u);
      return;
    }
    if (u.isNotEmpty && u != _urlWeb) {
      _seekAwal = _pPos;
      _sudahSeekAwal = false;
      w.loadRequest(Uri.parse(u));
    } else {
      await w.reload();
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && _pPos > 0) _pSeek(_pPos);
      });
    }
  }

  Widget _kartuGagalVideo() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  color: Colors.white70, size: 28),
              const SizedBox(height: 8),
              Text(
                  'Video tidak bisa dimuat. Periksa koneksi lalu coba lagi.',
                  textAlign: TextAlign.center,
                  style: _gaya(12, FontWeight.w400, _variant)),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                OutlinedButton(
                  onPressed: _tampilkanUlangMedia,
                  child: const Text('Coba lagi'),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () {
                    final u = _urlPlayer;
                    if (u.isNotEmpty) _bukaDiBrowser(context, u);
                  },
                  child: const Text('Buka di YouTube'),
                ),
              ]),
            ]),
      ),
    );
  }


  Widget _playerYtArea({required bool penuh}) {
    final c = _web;
    // Saat iklan YouTube tampil (tombol Lewati iklan ada di pemutar
    // asli) atau halaman login Netflix, sentuhan harus sampai ke
    // WebView — lapisan penangkap ketukan dan overlay dimatikan.
    final lolosSentuh = _ytIklan || (_gagalNf && _urlWeb.contains('/login'));
    // Kartu floating_play ala layout ruang nonton Rave:
    // thumbnail video melayang di pojok kanan bawah.
    final thumbFloating = (video?.thumb ?? '').isNotEmpty
        ? video!.thumb
        : (_videoIdYt.isNotEmpty
            ? 'https://i.ytimg.com/vi/$_videoIdYt/hqdefault.jpg'
            : '');
    return ColoredBox(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        if (_ytModeStream && _streamVideoCtrl != null)
          Video(controller: _streamVideoCtrl!, controls: NoVideoControls)
        else if (_streamMencoba && _streamVideoIdAktif == _videoIdYt)
          const Center(
            child: SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                  color: Colors.white70, strokeWidth: 2),
            ),
          )
        else if (c != null)
          WebViewWidget(controller: c)
        else
          const Center(
            child: SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                  color: Colors.white70, strokeWidth: 2),
            ),
          ),
        if (!lolosSentuh)
          LayoutBuilder(
          builder: (ctx, cons) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _ketukPlayer,
            onDoubleTapDown: (d) {
              if (d.localPosition.dx < cons.maxWidth / 2) {
                _lompatYt(-10);
              } else {
                _lompatYt(10);
              }
            },
            child: const SizedBox.expand(),
          ),
        ),
        if (_labelGeser.isNotEmpty)
          Align(
            alignment: _labelGeser.startsWith('-')
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: _LompatAnimasi(
                mundur: _labelGeser.startsWith('-'),
                label: _labelGeser,
              ),
            ),
          ),
        if (!_ytModeStream && (!_pSiap || _pBuffer || _webMuat < 100) &&
            !_gagalNf &&
            !_gagalMuatWeb &&
            !_ytIklan)
          const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                  color: Colors.white70, strokeWidth: 2),
            ),
          ),
        if (_modeYt && _gagalMuatWeb) _kartuGagalVideo(),
        if (_modeYt && !_overlayTampil && !lolosSentuh && !_gagalMuatWeb)
          Positioned(
            right: 12,
            bottom: 70,
            child: GestureDetector(
              onTap: _tampilOverlayYt,
              child: Container(
                width: 208,
                height: 117,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 4,
                        offset: const Offset(0, 2)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumbFloating.isNotEmpty)
                          Image.network(
                            thumbFloating,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Icon(Icons.play_circle_fill,
                                  color: Colors.white70, size: 36),
                            ),
                          ),
                        Center(
                          child: Icon(
                            Icons.play_circle_fill,
                            color:
                                Colors.white.withValues(alpha: 0.5),
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (!_modeYt && _gagalNf && _urlWeb.contains('/login'))
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Colors.black.withValues(alpha: 0.88),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(children: [
                const Expanded(
                  child: Text(
                    'Belum masuk Netflix. Masuk di halaman ini, lalu tekan Muat ulang.',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                TextButton(
                  onPressed: _tampilkanUlangMedia,
                  child: const Text('Muat ulang'),
                ),
                TextButton(
                  onPressed: () =>
                      _bukaDiBrowser(context, 'https://www.netflix.com'),
                  child: const Text('Browser'),
                ),
              ]),
            ),
          ),
        if (!_modeYt && _gagalNf && !_urlWeb.contains('/login'))
          Container(
            color: Colors.black.withValues(alpha: 0.9),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                    'Netflix tidak bisa diputar di sini. Buka di aplikasi Netflix untuk menonton.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    OutlinedButton(
                      onPressed: _tampilkanUlangMedia,
                      child: const Text('Coba lagi'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        final u = _urlPlayer;
                        if (u.isNotEmpty) _bukaDiBrowser(context, u);
                      },
                      child: const Text('Buka di aplikasi Netflix'),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        if (_overlayTampil && !lolosSentuh) _overlayPlayerYt(penuh),
        if (_rendererSiap)
          Positioned(
            right: 2,
            bottom: 2,
            width: 2,
            height: 2,
            child: RTCVideoView(_rendererJauh),
          ),
      ]),
    );
  }

  Widget _daftarChat() => ListView.builder(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        itemCount: pesan.length,
        itemBuilder: (c, i) => _barisPesan(pesan[i], i),
      );

  Future<void> _bukaChat() async {
    _chatTerbuka = true;
    _tandaBacaTs = DateTime.now().millisecondsSinceEpoch;
    if (_belumDibaca != 0 && mounted) setState(() => _belumDibaca = 0);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78),
      builder: (c) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F19).withValues(alpha: 0.92),
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(24)),
          border:
              const Border(top: BorderSide(color: _outlineVar)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(children: [
              Text('Obrolan', style: _gaya(15, FontWeight.w700)),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.pop(c),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ]),
          ),
          Flexible(child: _daftarChat()),
          _bilahObrolan(),
        ]),
      ),
    );
    _chatTerbuka = false;
    _tandaBacaTs = DateTime.now().millisecondsSinceEpoch;
    if (mounted) setState(() => _belumDibaca = 0);
  }

  /// Pantau level suara mic lokal & pasangan dari statistik WebRTC:
  /// indikator bicara untuk ikon mic, dan audio ducking (volume video
  /// diturunkan saat pasangan berbicara).
  void _mulaiTimerLevel() {
    _timerLevel?.cancel();
    _timerLevel = Timer.periodic(const Duration(milliseconds: 400), (_) async {
      final pc = _pc;
      if (pc == null || !_suaraAktif) return;
      try {
        final stats = await pc.getStats();
        double lokal = -1, jauh = -1;
        for (final r in stats) {
          final v = r.values;
          if ((v['kind'] ?? '').toString() != 'audio') continue;
          final lvl = (v['audioLevel'] as num?)?.toDouble();
          if (lvl == null) continue;
          final tipe = r.type.toLowerCase();
          if (tipe.contains('remote') || tipe.contains('inbound')) {
            jauh = lvl;
          } else {
            lokal = lvl;
          }
        }
        final akuBaru = lokal > 0.04;
        final jauhBaru = jauh > 0.05;
        if (mounted && (akuBaru != _akuBicara || jauhBaru != _pasanganBicara)) {
          setState(() {
            _akuBicara = akuBaru;
            _pasanganBicara = jauhBaru;
          });
        } else {
          _akuBicara = akuBaru;
          _pasanganBicara = jauhBaru;
        }
        if (_modePlayerBaru) {
          if (jauhBaru && !_sedangDuck) {
            _sedangDuck = true;
            if (!_pBisu) _pAturVolume((_pVolTerakhir * 0.35).round());
          } else if (!jauhBaru && _sedangDuck) {
            _sedangDuck = false;
            if (!_pBisu) _pAturVolume(_pVolTerakhir.round());
          }
        }
      } catch (_) {}
    });
  }

  void _stopTimerLevel() {
    _timerLevel?.cancel();
    _timerLevel = null;
    if (_sedangDuck) {
      _sedangDuck = false;
      if (_modePlayerBaru && !_pBisu) _pAturVolume(_pVolTerakhir.round());
    }
    if (mounted && (_akuBicara || _pasanganBicara)) {
      setState(() {
        _akuBicara = false;
        _pasanganBicara = false;
      });
    } else {
      _akuBicara = false;
      _pasanganBicara = false;
    }
  }

  Widget _kepalaYt() => Padding(
        padding: EdgeInsets.fromLTRB(
            8, 8 + MediaQuery.paddingOf(context).top, 8, 8),
        child: Row(children: [
          _tombolKepala(Icons.close, _keluarDialog),
          Expanded(
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F19).withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: const Text('Ell & Ubill',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5)),
              ),
            ),
          ),
          IconButton(
            onPressed: _gantiVideo,
            icon: const Icon(Icons.search_rounded, color: Colors.white),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.group_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 3),
            Text('${_jumlahPeserta > 0 ? _jumlahPeserta : 2}',
                style: _gaya(12, FontWeight.w700)),
          ]),
        ]),
      );

  /// Bilah bawah minimal ala Rave (§8): hanya Mic (tepi rose saat
  /// bicara, titik status sambung) dan Chat pembuka panel — di atas
  /// kaca tipis. Badge titik merah 8px bila ada pesan baru saat panel
  /// tertutup.
  Widget _bilahBawahMinimal() {
    final micNyala = _suaraAktif;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F19).withValues(alpha: 0.92),
          border: Border(
              top:
                  BorderSide(color: Colors.white.withValues(alpha: 0.10))),
        ),
        child: Row(children: [
          GestureDetector(
            onTap: _toggleSuara,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _akuBicara ? _rose : Colors.transparent,
                    width: _akuBicara ? 2.5 : 0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  micNyala ? Icons.mic_rounded : Icons.mic_off_rounded,
                  color: micNyala ? _rose : Colors.black54,
                  size: 22,
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: !micNyala
                        ? Colors.grey.shade600
                        : _suaraSambung
                            ? const Color(0xFF2ECC71)
                            : const Color(0xFFFFC312),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black, width: 2),
                  ),
                ),
              ),
            ]),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => setState(() {
              _panelChatBuka = !_panelChatBuka;
              if (_panelChatBuka) _belumDibaca = 0;
            }),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _panelChatBuka
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: _panelChatBuka ? Colors.black : Colors.white,
                  size: 22,
                ),
              ),
              if (!_panelChatBuka && _belumDibaca > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 1.5),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Bottom bar minimalis khusus mode YouTube: HANYA mic + chat,
  /// kaca transparan radius 28 di atas latar aplikasi.
  /// Bar obrolan menempel bawah (acuan 2A): mic bulat putih besar di kiri,
  /// kolom ketik di tengah, tombol gambar + kirim. Dipakai saat panel
  /// terbuka maupun tertutup.
  Widget _bilahObrolanRuang() {
    final teksKir = _inputCtrl.text.trim();
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        decoration: const BoxDecoration(color: Color(0xFF0F0F19)),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _inputCtrl,
              maxLines: 1,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              cursorColor: Colors.white,
              decoration: InputDecoration(
                hintText: 'Kirim pesan ke pasanganmu',
                hintStyle:
                    const TextStyle(color: Colors.white38, fontSize: 15),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _kirim(),
            ),
          ),
          _tombolIkonBar(Icons.image_outlined, _mediaSheet),
          _tombolIkonBar(
            teksKir.isEmpty ? Icons.send_rounded : Icons.send_rounded,
            _kirim,
            aktif: teksKir.isNotEmpty,
          ),
        ]),
      ),
    );
  }

  Widget _tombolIkonBar(IconData ikon, VoidCallback onTap,
          {bool aktif = true}) =>
      IconButton(
        onPressed: onTap,
        icon: Icon(ikon,
            color: aktif ? Colors.white : Colors.white38, size: 24),
      );


  String? _thumbVideoIni() {
    final v = video;
    if (v == null) return null;
    final t = _thumbUntuk(v.link, v.thumb);
    return t.isEmpty ? null : t;
  }

  Widget _pemutarSlimBar() => Container(
        height: 64,
        color: Colors.black,
        child: Row(children: [
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              video?.judul ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _gaya(13, FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() => _pemutarTersembunyi = false);
              _pPlay();
            },
            icon: const Icon(Icons.play_arrow_rounded,
                color: Colors.white, size: 30),
          ),
          const SizedBox(width: 8),
        ]),
      );

  Widget _buildYt(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: _layarPenuh
            ? _playerYtArea(penuh: true)
            : Stack(children: [
                const Positioned.fill(child: _RaveMeshBackground()),
                Column(children: [
                  _kepalaYt(),
                  if (_pemutarTersembunyi)
                    _pemutarSlimBar()
                  else
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _playerYtArea(penuh: false),
                    ),
                  if (!_kontrolDiAtasVideo && !_pemutarTersembunyi)
                    _barKontrolBawah(),
                  if (_panelChatBuka)
                    Expanded(
                      child: Column(children: [
                        GestureDetector(
                          onVerticalDragEnd: (d) {
                            if ((d.primaryVelocity ?? 0) > 250) {
                              setState(() => _panelChatBuka = false);
                            }
                          },
                          child: Container(
                            height: 22,
                            alignment: Alignment.center,
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color:
                                    Colors.white.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                        _areaObrolan(),
                        _bilahObrolanRuang(),
                      ]),
                    ),
                  _bilahBawahMinimal(),
                ]),
              ]),
      ),
    );
  }

  /// Strip diagnostik permanen di bawah pemutar portrait: mode yang
  /// sedang jalan + error terakhir, supaya yang terlihat di layar
  /// langsung bisa dilaporkan tanpa membuka pengaturan.
  Widget _stripDiagnostikYt() {
    final kualitas = _ytKualitasAktif.isNotEmpty
        ? _labelKualitasYt(_ytKualitasAktif)
        : 'Otomatis';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      color: Colors.black.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Mode: $_labelModePemutarYt • Kualitas: $kualitas',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _gaya(11, FontWeight.w600, _variant)),
          if (_streamErrorTerakhir.isNotEmpty)
            Text('Error: $_streamErrorTerakhir',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _gaya(11, FontWeight.w400, _amber)),
        ],
      ),
    );
  }

  Widget _lencanaStatus() {
    final teks = _bufferingDb
        ? 'Buffering…'
        : (_puterDb ? 'Berdua sedang memutar' : 'Jeda');
    final warna = _bufferingDb ? _amber : (_puterDb ? _online : _variant);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(teks, style: _gaya(11, FontWeight.w600)),
      ]),
    );
  }

  Widget _pemutarWeb() {
    final c = _web;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          if (c == null)
            const Center(child: CircularProgressIndicator(color: _rose))
          else
            WebViewWidget(controller: c),
          if (_webMuat < 100)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                  color: _rose, backgroundColor: Colors.transparent),
            ),
          Positioned(left: 10, bottom: 10, child: _lencanaStatus()),
          if (_rendererSiap)
            Positioned(
              right: 2,
              bottom: 2,
              width: 2,
              height: 2,
              child: RTCVideoView(_rendererJauh),
            ),
          if (!_puterDb && c != null)
            Center(
              child: Material(
                color: Colors.white.withValues(alpha: 0.25),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    _kontrol('play');
                    _kirimStatus(paksa: true);
                  },
                  child: const SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 28),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _pemutar() {
    if (browserAktif) return _pemutarWeb();
    final d = durasi;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: _surfaceDim,
        child: Stack(fit: StackFit.expand, children: [
          if (video != null)
            _gambarVideo(video!)
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2E1854), Color(0xFF121438)],
                ),
              ),
              child: const Center(
                  child: Icon(Icons.play_arrow_rounded,
                      color: _variant, size: 56)),
            ),
          Container(color: _surface.withValues(alpha: 0.2)),
          if (_rendererSiap)
            Positioned(
              right: 2,
              bottom: 2,
              width: 2,
              height: 2,
              child: RTCVideoView(_rendererJauh),
            ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _surface.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(video?.platform ?? 'Siap Nonton',
                      style: _gaya(12, FontWeight.w500)),
                ),
                const Spacer(),
                Material(
                  color: _surface.withValues(alpha: 0.5),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      final link = video?.link ?? '';
                      if (link.isEmpty) {
                        _toastDi(context, 'Belum ada video dipilih');
                      } else {
                        _bukaDiBrowser(context, link);
                      }
                    },
                    child: const SizedBox(
                      width: 28,
                      height: 28,
                      child: Icon(Icons.fullscreen,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ]),
              Expanded(
                child: Center(
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.25),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (video == null) {
                          _toastDi(context, 'Belum ada video dipilih');
                          return;
                        }
                        setState(() => putar = !putar);
                        _kirimStatus(paksa: true);
                      },
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(putar ? Icons.pause : Icons.play_arrow_rounded,
                            color: Colors.white, size: 28),
                      ),
                    ),
                  ),
                ),
              ),
              Row(children: [
                Text(_formatDetik(posisi),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500)),
                Expanded(
                  child: Slider(
                    value: posisi.clamp(0, d > 0 ? d : 1).toDouble(),
                    min: 0,
                    max: (d > 0 ? d : 1).toDouble(),
                    activeColor: Colors.white,
                    thumbColor: Colors.white,
                    onChanged: d > 0
                        ? (v) => setState(() => posisi = v.round())
                        : null,
                  ),
                ),
                Text(d > 0 ? _formatDetik(d) : '0:00',
                    style: _gaya(12, FontWeight.w500, _variant)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _barisPesan(Map<String, dynamic> m, int i) {
    final aku = m['aku'] == true;
    final nama = aku ? namaA : namaP;
    final gambar = (m['gambar'] ?? '').toString();
    final adaGambar = gambar.isNotEmpty && File(gambar).existsSync();
    return GestureDetector(
      onDoubleTap: () => _reaksiPesan(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Avatar(
              huruf: _huruf(nama),
              ukuran: 28,
              warna: aku ? _kEll : _kUbill,
              foto: aku ? fotoA : fotoP),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (adaGambar) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(File(gambar),
                          height: 160, width: 240, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 72,
                            width: 240,
                            color: _containerHigh,
                            child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image_outlined,
                                      color: Colors.white38, size: 22),
                                  SizedBox(height: 4),
                                  Text('Gambar tidak bisa dibuka',
                                      style: TextStyle(
                                          color: Colors.white38,
                                          fontSize: 11)),
                                ]),
                          )),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if ((m['teks'] ?? '').toString().isNotEmpty)
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '$nama: ',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                        TextSpan(
                            text: (m['teks'] ?? '').toString(),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14)),
                      ]),
                    ),
                ]),
          ),
          if ((m['reaksi'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _containerHigh.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text((m['reaksi'] ?? '').toString(),
                  style: const TextStyle(fontSize: 12)),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _areaObrolan() {
    return Expanded(
      child: Stack(children: [
        // Latar thumbnail yang diburamkan + gradien
        Positioned.fill(
          child: ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Transform.scale(
                scale: 1.25,
                child: video != null
                    ? _gambarVideo(video!)
                    : Container(color: _surfaceDim),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _surface.withValues(alpha: 0.2),
                _surface.withValues(alpha: 0.35),
                _surface.withValues(alpha: 0.85),
              ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 4,
          top: 24,
          child: Container(
            width: 2,
            height: 128,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        SingleChildScrollView(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(children: [
            // Pemberitahuan bergabung
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Avatar(
                  huruf: _huruf(namaA), ukuran: 24, warna: _kEll, foto: fotoA),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                    '${namaA.toLowerCase()} & ${namaP.toLowerCase()} bergabung',
                    style: _gaya(12, FontWeight.w400),
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              _Avatar(
                  huruf: _huruf(namaP),
                  ukuran: 24,
                  warna: _kUbill,
                  foto: fotoP),
            ]),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Obrolan',
                  style: _gaya(12, FontWeight.w700, _variant)),
            ),
            if (pesan.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                      'Belum ada obrolan. Kirim pesan pertama ke pasanganmu!',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                ),
              )
            else
              for (var i = 0; i < pesan.length; i++) _barisPesan(pesan[i], i),
          ]),
        ),
        if (sebut)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _outlineVar),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _barisSebut(namaP, _handleP, _kUbill, fotoP),
                _barisSebut(namaA, _handleA, _kEll, fotoA),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _barisSebut(String nama, String handle, List<Color> warna, String foto) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() {
            _inputCtrl.text = '${_inputCtrl.text} $handle '.trimLeft();
            _inputCtrl.selection = TextSelection.fromPosition(
                TextPosition(offset: _inputCtrl.text.length));
            sebut = false;
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            _Avatar(huruf: _huruf(nama), ukuran: 28, warna: warna, foto: foto),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nama, style: _gaya(14, FontWeight.w700)),
              Text(handle, style: _gaya(12, FontWeight.w400, _variant)),
            ]),
          ]),
        ),
      );

  Widget _bilahObrolan() {
    final adaTeks = _inputCtrl.text.trim().isNotEmpty;
    Widget tombolKecil(IconData ikon, VoidCallback onTap) => IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: onTap,
          icon: Icon(ikon, color: Colors.white, size: 20),
        );
    // Naik di atas navigation bar ponsel dan keyboard.
    final bawahSistem = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bawahBilah =
        (keyboard > bawahSistem ? keyboard : bawahSistem) + 10;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, bawahBilah),
      child: Row(children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _kirim,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(adaTeks ? Icons.send_rounded : Icons.mic_none_rounded,
                  color: _surface, size: 20),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _inputCtrl,
            style: _gaya(14, FontWeight.w400),
            cursorColor: Colors.white,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _kirim(),
            decoration: InputDecoration(
              hintText: 'Obrolan',
              hintStyle: const TextStyle(color: Colors.white70, fontSize: 14),
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: () => setState(() => sebut = !sebut),
          icon: Text('@', style: _gaya(17, FontWeight.w700)),
        ),
        tombolKecil(Icons.image_outlined, _mediaSheet),
        tombolKecil(Icons.group_outlined, _pesertaSheet),
        tombolKecil(Icons.public, () {
          _toastDi(context, 'Mode Privat: Hanya $namaA & $namaP');
        }),
      ]),
    );
  }

  Widget _sakelarKecil(bool nilai, ValueChanged<bool> onChanged) => Switch(
        value: nilai,
        onChanged: onChanged,
        activeThumbColor: _surface,
        activeTrackColor: Colors.white,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: _surfaceBright,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  Future<void> _tampilkanSheet(Widget isi) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: _outlineVar),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: SingleChildScrollView(child: isi),
        ),
      ),
    );
  }

  void _pengaturanRuang() {
    _tampilkanSheet(
      StatefulBuilder(
        builder: (c, setSheet) {
          void ubah(VoidCallback f) {
            setSheet(f);
            setState(f);
            _simpanRuang();
          }

          Widget seg(String teks, bool aktif, VoidCallback onTap) =>
              GestureDetector(
                onTap: onTap,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: aktif ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(teks,
                      style: TextStyle(
                          color: aktif ? _surface : _variant,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ),
              );

          Widget barisSakelar(String teks, bool nilai, ValueChanged<bool> onChanged) =>
              Row(children: [
                Expanded(child: Text(teks, style: _gaya(14, FontWeight.w400))),
                _sakelarKecil(nilai, onChanged),
              ]);

          return Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Text('$namaA & $namaP dapat mengubah pengaturan ruang.',
                    style: _gaya(12, FontWeight.w400, _variant)),
              ),
              IconButton(
                onPressed: () => Navigator.pop(c),
                icon: const Icon(Icons.close, color: _variant),
              ),
            ]),
            Row(children: [
              Expanded(child: Text('Pemutaran', style: _gaya(14, FontWeight.w400))),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: _containerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  seg('Langsung putar', !modeAntre,
                      () => ubah(() => modeAntre = false)),
                  seg('Masukkan antrean', modeAntre,
                      () => ubah(() => modeAntre = true)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text('Privasi', style: _gaya(14, FontWeight.w400))),
              const Icon(Icons.lock, color: _online, size: 16),
              const SizedBox(width: 4),
              Text('Hanya Berdua (Privat)',
                  style: _gaya(12, FontWeight.w500, _online)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: Text('Komunikasi', style: _gaya(14, FontWeight.w400))),
              GestureDetector(
                onTap: () => ubah(() => mic = !mic),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: mic ? _online : _containerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(mic ? Icons.mic_none_rounded : Icons.mic_off_rounded,
                        color: _teksDiAtas(mic), size: 16),
                    const SizedBox(width: 4),
                    Text('Mikrofon',
                        style: TextStyle(
                            color: _teksDiAtas(mic),
                            fontSize: 12,
                            fontWeight: FontWeight.w500)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => ubah(() => kamera = !kamera),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: kamera ? _online : _containerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                        kamera
                            ? Icons.videocam_outlined
                            : Icons.videocam_off_outlined,
                        color: _teksDiAtas(kamera),
                        size: 16),
                    const SizedBox(width: 4),
                    Text('Kamera',
                        style: TextStyle(
                            color: _teksDiAtas(kamera),
                            fontSize: 12,
                            fontWeight: FontWeight.w500)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            const Divider(color: _outlineVar, height: 1),
            const SizedBox(height: 8),
            barisSakelar('Lewati segmen sponsor', sponsor,
                (v) => ubah(() => sponsor = v)),
            barisSakelar('Blokir konten dewasa', dewasa,
                (v) => ubah(() => dewasa = v)),
            barisSakelar('Terjemahkan obrolan otomatis', terjemah,
                (v) => ubah(() => terjemah = v)),
            barisSakelar('Pemutar video mengambang (PiP)', pip,
                (v) => ubah(() => pip = v)),
            const SizedBox(height: 6),
            const Divider(color: _outlineVar, height: 1),
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.volume_up, color: _variant, size: 22),
              Expanded(
                child: Slider(
                  value: volume,
                  min: 0,
                  max: 100,
                  activeColor: Colors.white,
                  thumbColor: Colors.white,
                  onChanged: (v) => ubah(() => volume = v),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text('${volume.round()}%',
                    textAlign: TextAlign.right,
                    style: _gaya(12, FontWeight.w500, _variant)),
              ),
              const SizedBox(width: 8),
              Material(
                color: _containerHigh,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => ubah(() => bisukan = !bisukan),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(bisukan ? Icons.call_end : Icons.call,
                        color: bisukan ? _danger : _online, size: 18),
                  ),
                ),
              ),
            ]),
          ]);
        },
      ),
    );
  }

  void _pesertaSheet() {
    Widget baris(String nama, String keterangan, List<Color> warna, String foto) =>
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _containerHigh,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            _Avatar(huruf: _huruf(nama), ukuran: 40, warna: warna, foto: foto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nama, style: _gaya(15, FontWeight.w700)),
                    Text(keterangan,
                        style: _gaya(12, FontWeight.w400, _online)),
                  ]),
            ),
            const Icon(Icons.mic_none_rounded, color: _online, size: 20),
          ]),
        );

    _tampilkanSheet(
      Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
              child: Text('Peserta Ruang (2/2)',
                  style: _gaya(15, FontWeight.w700))),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: _variant),
          ),
        ]),
        const SizedBox(height: 8),
        baris(namaA, 'Daring • Host', _kEll, fotoA),
        baris(namaP, 'Daring • Pasangan', _kUbill, fotoP),
      ]),
    );
  }

  void _mediaSheet() {
    const pilihan = ['Google', 'Yandex', 'GIPHY', 'KLIPY', 'Kamera', 'Galeri'];
    _tampilkanSheet(
      Column(mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Kirim Media', style: _gaya(15, FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pilihan.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 44,
          ),
          itemBuilder: (c, i) => Material(
            color: _containerHigh,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                final nama = pilihan[i];
                Navigator.pop(c);
                if (nama == 'Kamera') {
                  _pilihGambar(ImageSource.camera);
                } else if (nama == 'Galeri') {
                  _pilihGambar(ImageSource.gallery);
                } else {
                  _toastDi(context, 'Membuka $nama');
                }
              },
              child: Center(
                  child: Text(pilihan[i],
                      style: _gaya(12, FontWeight.w500))),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _containerHigh,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ),
      ]),
    );
  }

  void _keluarDialog() {
    Widget kotak(IconData ikon, VoidCallback onTap) => Material(
          color: _containerHigh,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 40,
              child: Icon(ikon, color: Colors.white, size: 22),
            ),
          ),
        );

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Keluar?',
      barrierColor: const Color(0xA60A0A0A),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOut),
          ),
          child: child,
        ),
      ),
      pageBuilder: (c, _, __) => Center(
        child: Material(
          color: _panel,
          shape: _bentuk(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Keluar?', style: _gaya(20, FontWeight.w700)),
              const SizedBox(height: 16),
              Row(mainAxisSize: MainAxisSize.min, children: [
                kotak(Icons.close, () => Navigator.pop(c)),
                const SizedBox(width: 24),
                kotak(Icons.check, () async {
                  Navigator.pop(c);
                  setState(() => keluarLoading = true);
                  await Future<void>.delayed(const Duration(milliseconds: 600));
                  if (mounted) Navigator.pop(context);
                }),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_modeYt || _modeNf) return _buildYt(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _surface,
        resizeToAvoidBottomInset: false,
        body: Stack(children: [
          Column(children: [
            _kepala(),
            _pemutar(),
            _areaObrolan(),
            _bilahObrolan(),
          ]),
          if (keluarLoading)
            Positioned.fill(
              child: Container(
                color: _surface,
                child: Stack(children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                        child: Transform.scale(
                          scale: 1.25,
                          child: video != null
                              ? _gambarVideo(video!)
                              : Container(color: _surfaceDim),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4,
                    top: 0,
                    bottom: 0,
                    width: 2,
                    child: Center(
                      child: Container(
                        width: 2,
                        height: 96,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: SizedBox(
                          width: 10,
                          height: 10,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                                color: Colors.white, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Warna teks di atas tombol hijau (aktif) / abu (nonaktif).
Color _teksDiAtas(bool aktif) => aktif ? _surface : Colors.white;

// ------------------------------------------------- Kepala Pengaturan/Profil

String _handleProfil(String namaA) =>
    '@${namaA.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}_ubill';

Widget _sakelarNonton(bool nilai, ValueChanged<bool> onChanged) => Switch(
      value: nilai,
      onChanged: onChanged,
      activeThumbColor: _surface,
      activeTrackColor: Colors.white,
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: _surfaceBright,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

/// Kepala bersama halaman Pengaturan & Profil versi nonton:
/// panah kembali, grup, profil Ell, dan tab [Pengaturan | Profil].
Widget _kepalaPengaturanProfil({
  required BuildContext context,
  required String namaA,
  required String fotoA,
  required bool profilAktif,
  required VoidCallback onPengaturan,
  required VoidCallback onProfil,
  required VoidCallback onGrup,
}) {
  Widget segmen(IconData ikon, String label, bool aktif, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: aktif ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ikon, color: aktif ? _surface : _variant, size: 17),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: aktif ? _surface : _variant,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  return Container(
    // Ruang di bawah status bar ponsel supaya tombol kembali tidak tertutup.
    padding: EdgeInsets.fromLTRB(
        16, 12 + MediaQuery.paddingOf(context).top, 16, 12),
    decoration: BoxDecoration(
      color: _surface.withValues(alpha: 0.45),
      border: Border(
          bottom: BorderSide(color: _outlineVar.withValues(alpha: 0.4))),
    ),
    child: Column(children: [
      Row(children: [
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.pop(context),
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Icon(Icons.arrow_back, color: Colors.white, size: 22),
            ),
          ),
        ),
        const Spacer(),
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onGrup,
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Icon(Icons.group_outlined, color: Colors.white, size: 22),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        _Avatar(huruf: _huruf(namaA), ukuran: 56, warna: _kEll, foto: fotoA),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(namaA,
                      style: _gaya(20, FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _danger,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text('ID',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                ]),
                Text(_handleProfil(namaA),
                    style: _gaya(12, FontWeight.w400, _variant)),
                const SizedBox(height: 2),
                Row(children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        color: _online, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text('Daring', style: _gaya(12, FontWeight.w500, _online)),
                ]),
              ]),
        ),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _containerHigh.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(children: [
          Expanded(
              child: segmen(Icons.settings_outlined, 'Pengaturan',
                  !profilAktif, onPengaturan)),
          Expanded(
              child: segmen(
                  Icons.person_outline_rounded, 'Profil', profilAktif, onProfil)),
        ]),
      ),
    ]),
  );
}

// ---------------------------------------------------------- Pengaturan (gelap)

class PengaturanNontonPage extends StatefulWidget {
  const PengaturanNontonPage({super.key});

  @override
  State<PengaturanNontonPage> createState() => _PengaturanNontonState();
}

class _PengaturanNontonState extends State<PengaturanNontonPage> {
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String fotoA = '';
  String email = 'ell.ubill@gmail.com';
  Map<String, dynamic> setelan = _setelanDefault();
  String reaksi = '❤';

  static const _emojis = [
    ('❤', 'hati cinta love'),
    ('😂', 'tawa lucu lol'),
    ('🔥', 'api keren fire'),
    ('😍', 'suka jatuh cinta'),
    ('😭', 'nangis sedih'),
    ('👏', 'tepuk tangan'),
    ('🍿', 'popcorn film'),
    ('💜', 'ungu hati'),
    ('😮', 'kaget wow'),
    ('🥰', 'sayang senyum'),
    ('👍', 'jempol oke'),
    ('✨', 'bintang kilau'),
  ];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final prefs = await SharedPreferences.getInstance();
    final pasangan = await _muatPasangan();
    String mail = email;
    try {
      mail = FirebaseAuth.instance.currentUser?.email ?? mail;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      namaA = pasangan.a;
      namaP = pasangan.p;
      fotoA = pasangan.fotoA;
      email = mail;
      setelan = _bacaSetelan(prefs);
      reaksi = prefs.getString('ntn_reaksi') ?? '❤';
    });
  }

  bool get _rayAktif => setelan['backgroundTheme'] != 'Gelap Pekat';

  Future<void> _simpan({bool beriTahu = true}) async {
    await _tulisSetelan(setelan);
    if (beriTahu && mounted) _toastDi(context, 'Pengaturan disimpan');
  }

  void _ubah(String kunci, bool v) {
    setState(() => setelan[kunci] = v);
    _simpan();
  }

  void _keProfil() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ProfilNontonPage()),
    );
  }

  Future<void> _dialogInfo(String judul, String isi) {
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(judul, style: _gaya(18, FontWeight.w700)),
        content: Text(isi, style: _gaya(14, FontWeight.w400, _variant)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text('Tutup', style: _gaya(14, FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Future<void> _emojiSheet() async {
    var query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: _outlineVar),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: Text('Pilih Reaksi Cepat',
                        style: _gaya(15, FontWeight.w700))),
                IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close, color: _variant),
                ),
              ]),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: _containerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(children: [
                  const Icon(Icons.search, color: _variant, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setSheet(() => query = v),
                      style: _gaya(14, FontWeight.w400),
                      cursorColor: Colors.white,
                      decoration: InputDecoration(
                        hintText: 'Cari',
                        hintStyle: _gaya(14, FontWeight.w400, _variant),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _emojis
                    .where((e) => e.$2.contains(query.toLowerCase()))
                    .length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 44,
                ),
                itemBuilder: (_, i) {
                  final cocok = _emojis
                      .where((e) => e.$2.contains(query.toLowerCase()))
                      .toList();
                  return Material(
                    color: _containerHigh,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final pilih = cocok[i].$1;
                        Navigator.pop(c);
                        setState(() => reaksi = pilih);
                        final prefs =
                            await SharedPreferences.getInstance();
                        await prefs.setString('ntn_reaksi', pilih);
                        if (mounted) {
                          _toastDi(context, 'Pengaturan disimpan');
                        }
                      },
                      child: Center(
                          child: Text(cocok[i].$1,
                              style: const TextStyle(fontSize: 20))),
                    ),
                  );
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _pilihLatar() async {
    final pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: _outlineVar),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Latar belakang',
                  style: _gaya(15, FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            for (final opsi in ['Ray', 'Gelap Pekat'])
              ListTile(
                onTap: () => Navigator.pop(c, opsi),
                leading: Icon(
                  setelan['backgroundTheme'] == opsi
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: setelan['backgroundTheme'] == opsi
                      ? Colors.white
                      : _variant,
                ),
                title: Text(opsi, style: _gaya(14, FontWeight.w400)),
              ),
          ]),
        ),
      ),
    );
    if (pilihan == null || !mounted) return;
    setState(() => setelan['backgroundTheme'] = pilihan);
    _simpan();
  }

  void _gantiBahasa() {
    final kini = (setelan['language'] ?? 'Bahasa perangkat (Indonesia)').toString();
    final baru =
        kini.contains('Indonesia') ? 'English' : 'Bahasa perangkat (Indonesia)';
    setState(() => setelan['language'] = baru);
    _simpan(beriTahu: false);
    _toastDi(context, 'Bahasa: $baru');
  }

  Future<void> _hapusData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Hapus Akun?', style: _gaya(18, FontWeight.w700)),
        content: Text(
          'Akun Google kamu TIDAK dihapus. Tombol ini hanya menghapus data nonton di HP ini: obrolan, catatan berdua, galeri, reaksi, dan setelan ruang.',
          style: _gaya(14, FontWeight.w400, _variant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Batal', style: _gaya(14, FontWeight.w700, _variant)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('Hapus',
                style: _gaya(14, FontWeight.w700, _danger)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    for (final kunci in [
      'ntn_catatan',
      'ntn_bio',
      'ntn_bioTerlihat',
      'ntn_reaksi',
      'ntn_setelan',
      'ntn_disukai',
      'ntn_galeri',
      'ntn_obrolan',
      'ntn_ruang',
      'ntn_videoTerakhir',
    ]) {
      await prefs.remove(kunci);
    }
    setState(() {
      setelan = _setelanDefault();
      reaksi = '❤';
    });
    if (mounted) _toastDi(context, 'Data nonton dihapus dari HP ini');
  }

  Widget _judulSeksi(String teks) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(teks.toUpperCase(),
            style: TextStyle(
                color: _variant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1)),
      );

  Widget _kotak(List<Widget> isi) {
    final anak = <Widget>[];
    for (var i = 0; i < isi.length; i++) {
      if (i > 0) {
        anak.add(const Divider(color: _outlineVar, height: 1));
      }
      anak.add(isi[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVar),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: anak),
    );
  }

  Widget _baris({
    required IconData ikon,
    required String label,
    String sub = '',
    Widget? trailing,
    VoidCallback? onTap,
    Color warnaLabel = Colors.white,
  }) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(ikon, color: _variant, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _gaya(14, FontWeight.w400, warnaLabel)),
                    if (sub.isNotEmpty)
                      Text(sub,
                          style: _gaya(12, FontWeight.w400, _variant)),
                  ]),
            ),
            if (trailing != null) trailing,
          ]),
        ),
      );

  Widget _sakelar(String kunci) => _sakelarNonton(
      setelan[kunci] == true, (v) => _ubah(kunci, v));

  Widget _preferensi() {
    return _kotak([
      _baris(
        ikon: Icons.sentiment_satisfied,
        label: 'Reaksi cepat',
        sub: 'Ubah reaksi ketukan dua kali Anda ke pesan obrolan',
        trailing: Text(reaksi, style: const TextStyle(fontSize: 17)),
        onTap: _emojiSheet,
      ),
      _baris(
        ikon: Icons.translate,
        label: 'Terjemahkan otomatis pesan obrolan',
        sub: 'Terjemahkan otomatis pesan obrolan yang tidak sesuai dengan bahasa Anda',
        trailing: _sakelar('autoTranslate'),
      ),
      _baris(
        ikon: Icons.mail_outlined,
        label: 'Batasi undangan',
        sub: 'Hanya menerima undangan dari pasangan',
        trailing: _sakelar('restrictInvite'),
      ),
      _baris(
        ikon: Icons.location_off_outlined,
        label: 'Sembunyikan Lokasi',
        sub: 'Anda tidak akan terlihat di peta',
        trailing: _sakelar('hideLocation'),
      ),
      _baris(
        ikon: Icons.lock_outline_rounded,
        label: 'Privasi',
        sub: 'Hanya bisa diundang pasangan',
        trailing: _sakelar('privateCoupleOnly'),
      ),
      _baris(
        ikon: Icons.visibility_off_outlined,
        label: 'Sembunyikan Konten Dewasa',
        sub: 'Jangan tampilkan konten eksplisit',
        trailing: _sakelar('hideAdult'),
      ),
      _baris(
        ikon: Icons.wallpaper_outlined,
        label: 'Latar belakang',
        sub: (setelan['backgroundTheme'] ?? 'Ray').toString(),
        trailing: const Icon(Icons.chevron_right_rounded, color: _variant),
        onTap: _pilihLatar,
      ),
      _baris(
        ikon: Icons.cloud_outlined,
        label: 'Efek cuaca',
        sub: 'Data cuaca dari Open-Meteo dan MET Norway',
        trailing: _sakelar('weatherEffect'),
      ),
      _baris(
        ikon: Icons.language,
        label: 'Bahasa',
        sub: (setelan['language'] ?? '').toString(),
        trailing: const Icon(Icons.chevron_right_rounded, color: _variant),
        onTap: _gantiBahasa,
      ),
      _baris(
        ikon: Icons.vibration,
        label: 'Umpan balik haptik',
        sub: 'Bergetar saat diketuk dan saat ada tindakan',
        trailing: _sakelar('hapticFeedback'),
      ),
      _baris(
        ikon: Icons.picture_in_picture_alt,
        label: 'Pemutar video mengambang',
        sub: 'Memungkinkan video diputar di luar aplikasi',
        trailing: _sakelar('floatingPlayer'),
      ),
      _baris(
        ikon: Icons.volume_off,
        label: 'Bisukan saat audio lain diputar',
        sub: 'Bisukan audio aplikasi saat aplikasi lain memutar suara',
        trailing: _sakelar('muteOtherAudio'),
      ),
    ]);
  }

  Widget _mediaSosial() {
    final items = <(IconData?, String, String, String)>[
      (Icons.shopping_bag_outlined, 'Toko', 'https://www.tokopedia.com', ''),
      (Icons.photo_camera_outlined, 'Instagram',
          'https://www.instagram.com/ubill.ell', ''),
      (null, 'X', 'https://x.com', '𝕏'),
      (Icons.public, 'Facebook', 'https://www.facebook.com', ''),
      (Icons.music_note_rounded, 'TikTok', 'https://www.tiktok.com', ''),
      (Icons.graphic_eq, 'Spotify', 'https://open.spotify.com', ''),
      (Icons.forum_outlined, 'Discord', 'https://discord.com', ''),
      (Icons.play_circle_outline_rounded, 'YouTube',
          'https://www.youtube.com', ''),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVar),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 16,
          crossAxisSpacing: 8,
          mainAxisExtent: 64,
        ),
        itemBuilder: (_, i) {
          final (ikon, label, url, glyph) = items[i];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _bukaDiBrowser(context, url),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (ikon != null)
                Icon(ikon, color: _variant, size: 22)
              else
                Text(glyph,
                    style: const TextStyle(
                        color: _variant,
                        fontSize: 20,
                        fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(label, style: _gaya(12, FontWeight.w500, _variant)),
            ]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _surface,
        body: Stack(children: [
          _latarRay(_rayAktif),
          Column(children: [
            _kepalaPengaturanProfil(
              context: context,
              namaA: namaA,
              fotoA: fotoA,
              profilAktif: false,
              onPengaturan: () {},
              onProfil: _keProfil,
              onGrup: _keProfil,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
                children: [
                  _judulSeksi('Akun Saya'),
                  _kotak([
                    _baris(
                      ikon: Icons.account_circle_outlined,
                      label: 'Google',
                      sub: 'Masuk sebagai $email',
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: _variant),
                      onTap: () => _toastDi(
                          context, 'Akun Google terhubung: $email'),
                    ),
                  ]),
                  const SizedBox(height: 28),
                  _judulSeksi('Preferensi'),
                  _preferensi(),
                  const SizedBox(height: 28),
                  Row(children: [
                    const Icon(Icons.share_outlined,
                        color: _variant, size: 16),
                    const SizedBox(width: 8),
                    Text('MEDIA SOSIAL',
                        style: TextStyle(
                            color: _variant,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1)),
                  ]),
                  const SizedBox(height: 8),
                  _mediaSosial(),
                  const SizedBox(height: 28),
                  _judulSeksi('Bantuan'),
                  _kotak([
                    _baris(
                      ikon: Icons.mail_outline_rounded,
                      label: 'Hubungi kami',
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: _variant),
                      onTap: () => _dialogInfo('Hubungi kami',
                          'Kirim pesan ke $email untuk bantuan tentang aplikasi Ell & Ubill.'),
                    ),
                    _baris(
                      ikon: Icons.star_outline_rounded,
                      label: 'Tinjau Aplikasi',
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: _variant),
                      onTap: () => _dialogInfo('Tinjau Aplikasi',
                          'Terima kasih sudah memakai Ell & Ubill. Tinjauan terbaik adalah menonton bareng setiap malam.'),
                    ),
                    _baris(
                      ikon: Icons.help_outline_rounded,
                      label: 'Aplikasi berhenti di latar belakang?',
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: _variant),
                      onTap: () => _dialogInfo(
                        'Aplikasi berhenti di latar belakang?',
                        'Matikan penghemat baterai untuk Ell & Ubill: Pengaturan HP > Aplikasi > Ell & Ubill > Baterai > Tanpa batasan. Dengan begitu ruang nonton tidak berhenti saat layar mati.',
                      ),
                    ),
                    _baris(
                      ikon: Icons.delete_outline_rounded,
                      label: 'Hapus Akun',
                      warnaLabel: _danger,
                      trailing: const Icon(Icons.delete_outline_rounded,
                          color: _danger, size: 20),
                      onTap: _hapusData,
                    ),
                  ]),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text('1.0.0',
                        style: TextStyle(color: _variant, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// --------------------------------------------------------------- Profil (gelap)

class ProfilNontonPage extends StatefulWidget {
  const ProfilNontonPage({super.key});

  @override
  State<ProfilNontonPage> createState() => _ProfilNontonState();
}

class _ProfilNontonState extends State<ProfilNontonPage> {
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String fotoA = '';
  String fotoP = '';
  DateTime jadian = DateTime(2025, 12, 20);
  bool rayAktif = true;

  final _bioCtrl = TextEditingController();
  final _bioFocus = FocusNode();
  bool bioTerlihat = true;
  bool tampilSimpan = false;

  List<String> galeri = [];
  String? pratinjau;
  String rentang = 'Hari';
  int geser = 0;
  String pasanganTab = 'Teratas';
  String videoTab = 'Teratas';
  List<_Video> disukaiList = [];
  ({String site, String jam}) donutPusat = (site: 'Belum ada', jam: '0 jam');
  final _listCtrl = ScrollController();
  Stream<QuerySnapshot<Map<String, dynamic>>>? _aliranProfil;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _aliranProfil = FirebaseFirestore.instance
          .collection('riwayat')
          .orderBy('waktu', descending: true)
          .limit(50)
          .snapshots();
    }
    _muat();
  }

  @override
  void dispose() {
    _bioCtrl.dispose();
    _bioFocus.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final prefs = await SharedPreferences.getInstance();
    final pasangan = await _muatPasangan();
    List<String> g = [];
    try {
      final v = jsonDecode(prefs.getString('ntn_galeri') ?? '[]');
      if (v is List) g = v.map((e) => e.toString()).toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      namaA = pasangan.a;
      namaP = pasangan.p;
      fotoA = pasangan.fotoA;
      fotoP = pasangan.fotoP;
      jadian = DateTime.tryParse(prefs.getString('jadian') ?? '') ?? jadian;
      rayAktif = _bacaSetelan(prefs)['backgroundTheme'] != 'Gelap Pekat';
      _bioCtrl.text = prefs.getString('ntn_bio') ??
          'Nonton bareng setiap malam bareng kesayangan';
      bioTerlihat = prefs.getBool('ntn_bioTerlihat') ?? true;
      galeri = g;
      disukaiList = _bacaDisukai(prefs);
    });
  }

  void _kePengaturan() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PengaturanNontonPage()),
    );
  }

  Future<void> _tambahFoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null || !mounted) return;
    setState(() => galeri = [...galeri, x.path]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_galeri', jsonEncode(galeri));
    if (mounted) _toastDi(context, 'Foto ditambahkan ke galeri');
  }

  Future<void> _lihatFoto(String path) async {
    if (!File(path).existsSync()) return;
    final hapus = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(12),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(File(path)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Tutup', style: _gaya(14, FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('Hapus dari galeri',
                style: _gaya(14, FontWeight.w700, _danger)),
          ),
        ],
      ),
    );
    if (hapus != true || !mounted) return;
    setState(() => galeri = galeri.where((g) => g != path).toList());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_galeri', jsonEncode(galeri));
  }

  Future<void> _bukaVideoProfil(_Video v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ntn_videoTerakhir', jsonEncode(v.keJson()));
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
          builder: (_) =>
              RuangNontonPage(video: v)),
      (r) => r.isFirst,
    );
  }

  String _labelRentang() {
    final kini = DateTime.now();
    if (rentang == 'Hari') {
      final akhir = kini.add(Duration(days: geser * 30));
      final awal = akhir.subtract(const Duration(days: 29));
      return '${awal.day} ${_bulanSingkat[awal.month - 1]} – ${akhir.day} ${_bulanSingkat[akhir.month - 1]}  14 menit';
    }
    if (rentang == 'Bulan') {
      final t = DateTime(kini.year, kini.month + geser, 1);
      return '${_bulanSingkat[t.month - 1]} ${t.year}  14 menit';
    }
    return '${kini.year + geser}  14 menit';
  }

  Widget _labelSeksi(String teks) => Text(
        teks.toUpperCase(),
        style: TextStyle(
            color: _variant,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1),
      );

  Widget _segKecil(List<String> opsi, String aktif, ValueChanged<String> onTap) =>
      Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: _containerHigh,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in opsi)
              GestureDetector(
                onTap: () => onTap(o),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: o == aktif ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(o,
                      style: TextStyle(
                          color: o == aktif ? _surface : _variant,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ),
              ),
          ],
        ),
      );

  Widget _kartu(Widget child, {EdgeInsets? padding}) => Container(
        padding: padding ?? const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _outlineVar),
        ),
        child: child,
      );

  Widget _pratinjau() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _labelSeksi('Pratinjau Profil'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _containerHigh,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () => setState(() => pratinjau =
                    'Mode Pratinjau: Tampilan sebagai $namaP (Teman/Pasangan) — Bio & Galeri terlihat.'),
                child: const Text('Lihat sebagai teman'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _containerHigh,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () => setState(() => pratinjau =
                    'Mode Pratinjau: Tampilan sebagai Non-Teman — Ruang & Statistik disembunyikan.'),
                child: const Text('Lihat sebagai non-teman'),
              ),
            ),
          ]),
          if (pratinjau != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _containerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(pratinjau!, style: _gaya(12, FontWeight.w400, _cyan)),
            ),
          ],
        ],
      );

  Widget _bio() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text('Bio', style: _gaya(15, FontWeight.w700)),
            const Spacer(),
            IconButton(
              onPressed: () async {
                setState(() => bioTerlihat = !bioTerlihat);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('ntn_bioTerlihat', bioTerlihat);
                if (mounted) {
                  _toastDi(context,
                      bioTerlihat ? 'Bio terlihat semua orang' : 'Bio disembunyikan');
                }
              },
              icon: Icon(bioTerlihat ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: _variant, size: 20),
            ),
            IconButton(
              onPressed: () {
                setState(() => tampilSimpan = true);
                _bioFocus.requestFocus();
              },
              icon: const Icon(Icons.edit_outlined, color: _variant, size: 20),
            ),
          ]),
          const SizedBox(height: 4),
          _kartu(
            Column(children: [
              TextField(
                controller: _bioCtrl,
                focusNode: _bioFocus,
                style: _gaya(14, FontWeight.w400),
                cursorColor: Colors.white,
                onTap: () => setState(() => tampilSimpan = true),
                decoration: InputDecoration(
                  hintText: 'Tulis bio Anda di sini...',
                  hintStyle: _gaya(14, FontWeight.w400, _variant),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
              if (tampilSimpan)
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _surface,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () async {
                      final bio = _bioCtrl.text.trim();
                      setState(() {
                        _bioCtrl.text = bio;
                        tampilSimpan = false;
                      });
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('ntn_bio', bio);
                      if (mounted) _toastDi(context, 'Bio disimpan');
                    },
                    child: const Text('Simpan'),
                  ),
                ),
            ]),
          ),
        ],
      );

  Widget _galeri() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Galeri Foto', style: _gaya(15, FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: galeri.length + 1,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 104,
            ),
            itemBuilder: (_, i) {
              if (i == galeri.length) {
                return Material(
                  color: _panel,
                  shape: _bentuk(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _tambahFoto,
                    child: const Center(
                        child: Icon(Icons.add, color: _variant, size: 28)),
                  ),
                );
              }
              final path = galeri[i];
              final ada = File(path).existsSync();
              return Material(
                color: _container,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _lihatFoto(path),
                  child: ada
                      ? Image.file(File(path), fit: BoxFit.cover)
                      : const Center(
                          child: Icon(Icons.photo_outlined,
                              color: _variant, size: 28)),
                ),
              );
            },
          ),
        ],
      );

  Widget _metrik(String label, String nilai, {bool hijau = false}) => _kartu(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: _gaya(12, FontWeight.w400, _variant)),
          const SizedBox(height: 4),
          Text(nilai,
              style: _gaya(15, FontWeight.w700, hijau ? _online : Colors.white)),
        ]),
      );

  Widget _statistik() {
    final labelY =
        rentang == 'Hari' ? ['0,3 j', '0,2 j', '0,1 j'] : rentang == 'Bulan'
            ? ['40 j', '20 j', '0 j']
            : ['150 j', '75 j', '0 j'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text('Statistik', style: _gaya(15, FontWeight.w700)),
          const Spacer(),
          _segKecil(['Hari', 'Bulan', 'Tahun'], rentang,
              (v) => setState(() => rentang = v)),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _outlineVar),
          ),
          child: Row(children: [
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => setState(() => geser--),
              icon: const Icon(Icons.chevron_left_rounded,
                  color: _variant, size: 20),
            ),
            Expanded(
              child: Text(_labelRentang(),
                  textAlign: TextAlign.center,
                  style: _gaya(12, FontWeight.w400, Colors.white)),
            ),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => setState(() => geser++),
              icon: const Icon(Icons.chevron_right_rounded,
                  color: _variant, size: 20),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _metrik('Status Daring', 'Daring • Berdua', hijau: true)),
          const SizedBox(width: 10),
          Expanded(
              child: _metrik('Tanggal Bergabung', _formatTanggalLengkap(jadian))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _metrik('Sesi Terlama', '0 menit')),
          const SizedBox(width: 10),
          Expanded(child: _metrik('Total Waktu Nonton', '0 menit')),
        ]),
        const SizedBox(height: 12),
        _kartu(
          SizedBox(
            height: 128,
            child: Row(children: [
              SizedBox(
                width: 36,
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final y in labelY)
                        Text(y, style: _gaya(12, FontWeight.w400, _variant)),
                    ]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomPaint(
                  painter: rentang == 'Hari'
                      ? _GrafikGarisPainter()
                      : _GrafikBatangPainter(),
                  size: Size.infinite,
                ),
              ),
            ]),
          ),
          padding: const EdgeInsets.all(16),
        ),
      ],
    );
  }

  Widget _pasangan() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _labelSeksi('Pasangan'),
            const Spacer(),
            _segKecil(['Teratas', 'Tren'], pasanganTab,
                (v) => setState(() => pasanganTab = v)),
            const SizedBox(width: 8),
            const Icon(Icons.visibility_outlined, color: _variant, size: 18),
            const SizedBox(width: 8),
            const Icon(Icons.sort_rounded, color: _variant, size: 18),
          ]),
          const SizedBox(height: 10),
          _kartu(
            Row(children: [
              SizedBox(
                width: 70,
                height: 44,
                child: Stack(children: [
                  _Avatar(
                      huruf: _huruf(namaA), ukuran: 44, warna: _kEll, foto: fotoA),
                  Positioned(
                    left: 26,
                    child: _Avatar(
                        huruf: _huruf(namaP),
                        ukuran: 44,
                        warna: _kUbill,
                        foto: fotoP),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$namaA & $namaP',
                          style: _gaya(15, FontWeight.w700)),
                      Text('Pasangan Utama • Daring',
                          style: _gaya(12, FontWeight.w400, _online)),
                    ]),
              ),
            ]),
          ),
        ],
      );

  Widget _ubinVideo(_Video v) => InkWell(
        onTap: () => _bukaVideoProfil(v),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(fit: StackFit.expand, children: [
                _gambarVideo(v, ukuranIkon: 24),
                if (v.durasi.isNotEmpty)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: _surface.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(v.durasi,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10)),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          Text(v.judul,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _gaya(12, FontWeight.w700)),
          Text('1 tayangan', style: _gaya(12, FontWeight.w400, _variant)),
        ]),
      );

  Widget _gridVideo(List<_Video> daftar) {
    if (daftar.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text('Belum ada video di daftar ini.',
              style: TextStyle(color: _variant, fontSize: 12)),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: daftar.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 8,
        mainAxisExtent: 118,
      ),
      itemBuilder: (_, i) => _ubinVideo(daftar[i]),
    );
  }

  Widget _video() {
    if (videoTab == 'Disukai') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kepalaVideo(),
          const SizedBox(height: 12),
          _gridVideo(disukaiList),
        ],
      );
    }
    if (_aliranProfil == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kepalaVideo(),
          const SizedBox(height: 12),
          _gridVideo(const []),
        ],
      );
    }
    final aliran = _aliranProfil!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kepalaVideo(),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: aliran,
          builder: (_, s) {
            if (!s.hasData) {
              return _gridVideo(const []);
            }
            final daftar = s.data!.docs.map((d) {
              final link = (d.data()['link'] ?? '').toString();
              final u = Uri.tryParse(link) ?? Uri();
              return _Video(
                id: d.id,
                judul: (d.data()['judul'] ?? '').toString(),
                platform: _sumberDariUri(u),
                link: link,
                thumb: _thumbUntuk(link, ''),
              );
            }).toList();
            return _gridVideo(daftar);
          },
        ),
      ],
    );
  }

  Widget _kepalaVideo() => Row(children: [
        Text('Video', style: _gaya(15, FontWeight.w700)),
        const Spacer(),
        _segKecil(['Teratas', 'Riwayat', 'Disukai'], videoTab,
            (v) => setState(() => videoTab = v)),
      ]);

  Widget _mediaSosial() {
    final items = <(Widget, String)>[
      (const Icon(Icons.camera_alt_outlined, color: _variant, size: 24),
          'https://www.instagram.com/ubill.ell'),
      (const Text('𝕏',
          style: TextStyle(
              color: _variant, fontSize: 20, fontWeight: FontWeight.w700)),
          'https://x.com'),
      (const Icon(Icons.public, color: _variant, size: 24),
          'https://www.facebook.com'),
      (const Icon(Icons.music_note_rounded, color: _variant, size: 24),
          'https://www.tiktok.com'),
      (const Icon(Icons.graphic_eq, color: _variant, size: 24),
          'https://open.spotify.com'),
      (const Icon(Icons.forum_outlined, color: _variant, size: 24),
          'https://discord.com'),
      (const Icon(Icons.play_circle_outline_rounded,
          color: _variant, size: 24), 'https://www.youtube.com'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (ikon, url) in items)
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => _bukaDiBrowser(context, url),
            icon: ikon,
          ),
      ],
    );
  }

  Widget _minat() {
    const legenda = [
      ('Netflix', '14 jam', _danger),
      ('Disney+', '5 jam', _cyan),
      ('YouTube', '3 jam', _amber),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelSeksi('Minat (Situs)'),
        const SizedBox(height: 10),
        _kartu(
          Row(children: [
            GestureDetector(
              onTapDown: (detail) {
                const ukuran = 128.0;
                final dx = detail.localPosition.dx - ukuran / 2;
                final dy = detail.localPosition.dy - ukuran / 2;
                var sudut = atan2(dy, dx) + pi / 2;
                if (sudut < 0) sudut += 2 * pi;
                final fraksi = sudut / (2 * pi);
                setState(() {
                  donutPusat = fraksi < 14 / 22
                      ? (site: 'Netflix', jam: '14 jam')
                      : fraksi < 19 / 22
                          ? (site: 'Disney+', jam: '5 jam')
                          : (site: 'YouTube', jam: '3 jam');
                });
              },
              child: SizedBox(
                width: 128,
                height: 128,
                child: Stack(alignment: Alignment.center, children: [
                  CustomPaint(
                    painter: _DonatPainter(),
                    size: const Size(128, 128),
                  ),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(donutPusat.site,
                        style: _gaya(12, FontWeight.w700)),
                    Text(donutPusat.jam,
                        style: _gaya(12, FontWeight.w400, _variant)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(children: [
                for (final (nama, jam, warna) in legenda)
                  InkWell(
                    onTap: () => setState(
                        () => donutPusat = (site: nama, jam: jam)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: warna, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Text(nama, style: _gaya(12, FontWeight.w400)),
                        const Spacer(),
                        Text(jam,
                            style: _gaya(12, FontWeight.w500, _variant)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
          padding: const EdgeInsets.all(16),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _surface,
        body: Stack(children: [
          _latarRay(rayAktif),
          Column(children: [
            _kepalaPengaturanProfil(
              context: context,
              namaA: namaA,
              fotoA: fotoA,
              profilAktif: true,
              onPengaturan: _kePengaturan,
              onProfil: () {},
              onGrup: () {
                _listCtrl.animateTo(
                  0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                );
              },
            ),
            Expanded(
              child: ListView(
                controller: _listCtrl,
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 32 + MediaQuery.paddingOf(context).bottom),
                children: [
                  _pratinjau(),
                  const SizedBox(height: 28),
                  _bio(),
                  const SizedBox(height: 28),
                  _galeri(),
                  const SizedBox(height: 28),
                  _statistik(),
                  const SizedBox(height: 28),
                  _pasangan(),
                  const SizedBox(height: 28),
                  _video(),
                  const SizedBox(height: 28),
                  Row(children: [
                    const Icon(Icons.share_outlined,
                        color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    _labelSeksi('Media Sosial'),
                  ]),
                  const SizedBox(height: 10),
                  _mediaSosial(),
                  const SizedBox(height: 28),
                  _minat(),
                ],
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _GrafikGarisPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const titik = [
      [8.0, 75.0],
      [48.0, 55.0],
      [88.0, 65.0],
      [130.0, 30.0],
      [172.0, 45.0],
      [212.0, 20.0],
      [252.0, 35.0],
    ];
    Offset ke(int i) => Offset(
        titik[i][0] / 260 * s.width, titik[i][1] / 100 * s.height);
    final path = Path()..moveTo(ke(0).dx, ke(0).dy);
    for (var i = 1; i < titik.length; i++) {
      path.lineTo(ke(i).dx, ke(i).dy);
    }
    c.drawPath(
      path,
      Paint()
        ..color = _online
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final i in [3, 5]) {
      c.drawCircle(ke(i), 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GrafikBatangPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const tinggi = [0.45, 0.7, 0.55, 0.85, 0.62, 1.0];
    final celah = s.width / 6;
    final lebar = celah * 0.55;
    final cat = Paint()..color = _cyan;
    for (var i = 0; i < 6; i++) {
      final h = tinggi[i] * (s.height - 8);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
            celah * i + (celah - lebar) / 2, s.height - h, lebar, h),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      c.drawRRect(rect, cat);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DonatPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final pusat = Offset(s.width / 2, s.height / 2);
    final radius = s.width / 2 - 8;
    final rect = Rect.fromCircle(center: pusat, radius: radius);
    // Latar lingkaran penuh
    c.drawCircle(
      pusat,
      radius,
      Paint()
        ..color = _containerHigh
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14,
    );
    const potongan = [
      (14.0, _danger),
      (5.0, _cyan),
      (3.0, _amber),
    ];
    var mulai = -pi / 2;
    for (final (jam, warna) in potongan) {
      final sapuan = jam / 22 * 2 * pi;
      c.drawArc(
        rect,
        mulai,
        sapuan,
        false,
        Paint()
          ..color = warna
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
      mulai += sapuan;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
