import 'dart:convert';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _surface = Color(0xFF0A0A0A);
const _container = Color(0xFF1C1C22);
const _containerHigh = Color(0xFF262626);
const _outlineVar = Color(0xFF27272F);
const _variant = Color(0xFFA1A1AA);
const _online = Color(0xFF2ECC71);
const _rose = Color(0xFFFF4D8D);
const _kaca = Color(0xB81C1C22);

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

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String cari = '';
  bool bukaBanner = false;
  CollectionReference<Map<String, dynamic>>? _riwayat;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _aliran;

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

  // Nama diambil dari data yang sama dengan tab Profil
  Future<void> _muatProfil() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonDecode(prefs.getString('profil') ?? '{}');
      if (data is! Map || !mounted) return;
      final a = (data['a_nama'] ?? '').toString().trim();
      final p = (data['p_nama'] ?? '').toString().trim();
      setState(() {
        if (a.isNotEmpty) namaA = a;
        if (p.isNotEmpty) namaP = p;
      });
    } catch (_) {}
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  String? _idYoutube(Uri u) {
    if (u.host.contains('youtu.be') && u.pathSegments.isNotEmpty) {
      return u.pathSegments.first;
    }
    if (!u.host.contains('youtube.com')) return null;
    if (u.queryParameters['v'] != null) return u.queryParameters['v'];
    if (u.pathSegments.length > 1) return u.pathSegments[1];
    return null;
  }

  String _sumber(Uri u) {
    final h = u.host.toLowerCase();
    if (h.contains('youtu')) return 'YouTube';
    if (h.contains('netflix')) return 'Netflix';
    if (h.contains('primevideo')) return 'Prime';
    if (h.contains('disney') || h.contains('hotstar')) return 'Disney+';
    return 'Web';
  }

  Future<void> _buka(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok) _pesan('Link tidak bisa dibuka');
    } catch (_) {
      _pesan('Link tidak bisa dibuka');
    }
  }

  Future<void> _simpan(String link, String judul) async {
    var teks = link.trim();
    if (!teks.startsWith('http')) teks = 'https://$teks';
    final u = Uri.tryParse(teks);
    if (u == null || !u.host.contains('.')) {
      _pesan('Link belum benar');
      return;
    }
    try {
      await _riwayat!.add({
        'judul': judul.trim().isEmpty ? u.host : judul.trim(),
        'link': teks,
        'waktu': Timestamp.now(),
      });
    } catch (_) {
      _pesan('Gagal menyimpan. Cek Firestore dan Rules.');
    }
  }

  Future<void> _tambah() async {
    if (_riwayat == null) {
      _pesan('Firebase belum tersambung');
      return;
    }
    var link = '';
    var judul = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Nonton apa?', style: _gaya(20, FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            style: _gaya(15, FontWeight.w400),
            cursorColor: Colors.white,
            decoration: _dekor('Tempel link'),
            keyboardType: TextInputType.url,
            onChanged: (v) => link = v,
          ),
          TextField(
            style: _gaya(15, FontWeight.w400),
            cursorColor: Colors.white,
            decoration: _dekor('Judul'),
            onChanged: (v) => judul = v,
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Batal', style: _gaya(14, FontWeight.w700, _variant))),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.white, foregroundColor: _surface),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && link.trim().isNotEmpty) await _simpan(link, judul);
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

  void _menuAvatar() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _containerHigh,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            _menuTombol(c, Icons.settings_outlined, 'Pengaturan'),
            const SizedBox(width: 12),
            _menuTombol(c, Icons.person_outline_rounded, 'Profil'),
          ]),
        ),
      ),
    );
  }

  Widget _menuTombol(BuildContext c, IconData ikon, String teks) => Expanded(
        child: Material(
          color: _container,
          shape: _bentuk(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.pop(c);
              _pesan('$teks belum dibuat');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(children: [
                Icon(ikon, color: Colors.white, size: 26),
                const SizedBox(height: 8),
                Text(teks, style: _gaya(14, FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );

  void _aktivitas() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: _containerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Aktivitas $namaA & $namaP',
            style: _gaya(18, FontWeight.w700)),
        content: Text('Belum ada aktivitas baru.',
            style: _gaya(14, FontWeight.w400, _variant)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text('Tutup', style: _gaya(14, FontWeight.w700))),
        ],
      ),
    );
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
          onTap: _menuAvatar,
          child: Stack(clipBehavior: Clip.none, children: [
            _Avatar(huruf: _huruf(namaA), ukuran: 40, warna: _kEll),
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: _online,
                  shape: BoxShape.circle,
                  border: Border.all(color: _surface, width: 2),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text('$namaA & $namaP',
              overflow: TextOverflow.ellipsis,
              style: _gaya(20, FontWeight.w700)),
        ),
        IconButton(
          onPressed: _aktivitas,
          icon: Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.group_outlined, color: Colors.white, size: 26),
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 10,
                height: 10,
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
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'JAGA ${namaP.toUpperCase()} DAN ${namaA.toUpperCase()} TETAP LANGGENG',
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
          onTap: () => _buka(link),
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
                          style: _gaya(14, FontWeight.w700)),
                      Row(children: [
                        _Avatar(huruf: _huruf(namaA), ukuran: 22, warna: _kEll),
                        const SizedBox(width: 4),
                        _Avatar(
                            huruf: _huruf(namaP), ukuran: 22, warna: _kUbill),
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

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: _surface,
        child: Stack(children: [
          const Positioned.fill(child: RepaintBoundary(child: _RayBackground())),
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
                const SizedBox(height: 24),
                Text('Riwayat', style: _gaya(20, FontWeight.w700)),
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
              onPressed: _tambah,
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
  const _Avatar(
      {required this.huruf, required this.ukuran, required this.warna});

  @override
  Widget build(BuildContext context) => Container(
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

// ------------------------------------------------------- Latar belakang "Ray"

class _Orb {
  final double x, y, r, a;
  final int cr, cg, cb;
  const _Orb(this.x, this.y, this.r, this.cr, this.cg, this.cb, this.a);
}

const _orbs = [
  _Orb(45, 110, 200, 215, 110, 28, 0.54),
  _Orb(310, 140, 210, 138, 38, 175, 0.55),
  _Orb(185, 380, 220, 34, 92, 215, 0.48),
  _Orb(75, 650, 215, 198, 102, 32, 0.48),
  _Orb(315, 740, 210, 72, 42, 165, 0.46),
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
    c.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B1C4B), Color(0xFF2E1854), Color(0xFF121438)],
        ).createShader(full),
    );

    final k = max(s.width / 390, s.height / 884);
    c.save();
    c.translate((s.width - 390 * k) / 2, (s.height - 884 * k) / 2);
    c.scale(k);

    final t = w.t;
    for (var i = 0; i < _orbs.length; i++) {
      final o = _orbs[i];
      final cx = o.x + sin(t * 0.004 + i * 1.7) * 16;
      final cy = o.y + cos(t * 0.003 + i * 2.3) * 16;
      final pusat = Offset(cx, cy);
      c.drawCircle(
        pusat,
        o.r,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.fromRGBO(o.cr, o.cg, o.cb, o.a),
            Color.fromRGBO(o.cr, o.cg, o.cb, 0),
          ]).createShader(Rect.fromCircle(center: pusat, radius: o.r)),
      );
    }

    final cat = Paint();
    for (final b in w.beads) {
      cat.color = _refract[b.ci].withAlpha((b.a * 255).round());
      c.drawCircle(Offset(b.x, b.y), b.r, cat);
      cat.color = Color.fromRGBO(255, 255, 255, b.a * 0.9);
      c.drawCircle(
          Offset(b.x - b.r * 0.3, b.y - b.r * 0.3), b.r * 0.35, cat);
    }

    for (final d in w.drops) {
      final jejak = Rect.fromLTRB(d.x - d.r, d.y - d.len, d.x + d.r, d.y);
      c.drawLine(
        Offset(d.x, d.y - d.len),
        Offset(d.x, d.y),
        Paint()
          ..strokeWidth = d.r * 0.7
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withAlpha(0),
              d.blob ? const Color(0x33FFA83A) : const Color(0x26FFFFFF),
            ],
          ).createShader(jejak),
      );
      final pusat = Offset(d.x, d.y);
      c.drawCircle(
        pusat,
        d.r,
        Paint()
          ..color =
              d.blob ? const Color(0x55FFA83A) : const Color(0x24FFFFFF),
      );
      c.drawCircle(
        pusat,
        d.r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x59FFFFFF),
      );
      c.drawCircle(
        Offset(d.x - d.r * 0.3, d.y - d.r * 0.35),
        d.r * 0.28,
        Paint()..color = const Color(0xB3FFFFFF),
      );
    }

    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
              color: const Color(0x730A0A0A),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (_, __) => CustomPaint(
                          painter: _GlobePainter(_c.value * 2 * pi)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('ID Indonesia', style: _gaya(17, FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('Ketuk di mana saja untuk menutup',
                      style: _gaya(12, FontWeight.w400, _variant)),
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
