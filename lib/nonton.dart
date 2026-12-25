import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

const _surface = Color(0xFF0A0A0A);
const _container = Color(0xFF1C1C22);
const _containerHigh = Color(0xFF262626);
const _outlineVar = Color(0xFF27272F);
const _variant = Color(0xFFA1A1AA);
const _online = Color(0xFF2ECC71);
const _rose = Color(0xFFFF4D8D);
const _danger = Color(0xFFFF5449);

Color _rgba(int r, int g, int b, double a) =>
    Color.fromRGBO(r, g, b, a.clamp(0.0, 1.0).toDouble());

class _Tonton {
  final String judul;
  final String platform;
  final String? thumb;
  const _Tonton(this.judul, this.platform, [this.thumb]);
}

const _contoh = <_Tonton>[
  _Tonton('Contoh: nonton malam Minggu berdua', 'Netflix'),
  _Tonton('Contoh: video lucu favorit kita', 'YouTube'),
  _Tonton('Contoh: film romantis akhir pekan', 'prime'),
];

// ───────────────────────── Halaman Beranda Nonton ─────────────────────────

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => NontonPageState();
}

class NontonPageState extends State<NontonPage> {
  final TextEditingController _cari = TextEditingController();
  bool _bannerBuka = false;
  bool _bumi = false;

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  void _segera(String nama) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$nama belum dibuat, menyusul berikutnya')),
    );
  }

  void _menuAvatar() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: const BoxDecoration(
          color: Color(0xF21C1C22),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: _outlineVar)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF3A3A44),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _tombolPil(Icons.settings, 'Pengaturan', () {
                    Navigator.pop(c);
                    _segera('Pengaturan');
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _tombolPil(Icons.person, 'Profil', () {
                    Navigator.pop(c);
                    _segera('Profil');
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tombolPil(IconData ikon, String teks, VoidCallback aksi) {
    return Material(
      color: _containerHigh,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: aksi,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ikon, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(
                teks,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _panelAktivitas() {
    showDialog(
      context: context,
      barrierColor: const Color(0xA60A0A0A),
      builder: (c) => Dialog(
        alignment: Alignment.topCenter,
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xF21C1C22),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _outlineVar),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Aktivitas Ell & Ubill',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(c),
                    child: const Icon(Icons.close, color: _variant),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _barisAktivitas('U', _kUbill, 'Ubill sedang daring & siap nonton bareng',
                  'Baru saja', _online),
              const SizedBox(height: 10),
              _barisAktivitas(
                  'E', _kEll, 'Ell siap nonton bareng malam ini', '1 jam lalu', _variant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barisAktivitas(
      String huruf, List<Color> warna, String teks, String waktu, Color warnaWaktu) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xB3262626),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _Avatar(huruf: huruf, ukuran: 36, warna: warna),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(teks,
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                const SizedBox(height: 2),
                Text(waktu,
                    style: TextStyle(
                        color: warnaWaktu,
                        fontSize: 12,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _cari.text.trim().toLowerCase();
    final daftar = _contoh
        .where((v) =>
            v.judul.toLowerCase().contains(q) ||
            v.platform.toLowerCase().contains(q))
        .toList();

    return Material(
      color: _surface,
      child: Stack(
        children: [
          const Positioned.fill(child: RepaintBoundary(child: _RayBackground())),
          const Positioned.fill(
            child: IgnorePointer(child: ColoredBox(color: Color(0x1A0A0A0A))),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(),
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                    children: [
                      _kolomCari(),
                      const SizedBox(height: 12),
                      _banner(),
                      const SizedBox(height: 12),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          children: [
                            Icon(Icons.public, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Riwayat',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (daftar.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            q.isNotEmpty
                                ? 'Tidak ada riwayat tontonan yang cocok.'
                                : 'Belum ada riwayat nonton berdua. Tekan tombol + untuk mulai nonton bareng.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: _variant, fontSize: 14),
                          ),
                        )
                      else
                        for (final v in daftar) ...[
                          _kartu(v),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 24,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 8,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _segera('Pemilih Platform'),
                child: const SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(Icons.add, color: _surface, size: 28),
                ),
              ),
            ),
          ),
          if (_bumi)
            Positioned.fill(
              child: _GlobeOverlay(onClose: () => setState(() => _bumi = false)),
            ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: _menuAvatar,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const _Avatar(
                    huruf: 'E',
                    ukuran: 36,
                    warna: _kEll,
                    garis: Color(0xCCFFFFFF),
                    tebalGaris: 2,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _online,
                        shape: BoxShape.circle,
                        border: Border.all(color: _surface, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          GestureDetector(
            onTap: _panelAktivitas,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.people, color: Colors.white, size: 26),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: _rose, shape: BoxShape.circle),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kolomCari() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x660A0A0A),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, color: Colors.white, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _cari,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              cursorColor: Colors.white,
              decoration: const InputDecoration(
                hintText: 'Cari',
                hintStyle: TextStyle(color: _variant, fontSize: 14),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() => _bumi = true);
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.public, color: Color(0xE6FFFFFF), size: 22),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0x660A0A0A),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            InkWell(
              onTap: () => setState(() => _bannerBuka = !_bannerBuka),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'JAGA UBILL DAN ELL TETAP LANGGENG',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: _bannerBuka ? 0.5 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: const Icon(Icons.expand_more, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            if (_bannerBuka)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 2, 16, 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Jaga ruang nonton Ell & Ubill tetap aktif dan sinkron tanpa jeda. Pastikan koneksi stabil agar kalian berdua selalu terhubung kapan saja.',
                    style: TextStyle(
                      color: Color(0xD9FFFFFF),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kartu(_Tonton v) {
    return Material(
      color: const Color(0x730A0A0A),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _segera('Ruang Nonton'),
        child: SizedBox(
          height: 96,
          child: Row(
            children: [
              Expanded(
                flex: 43,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF262632), Color(0xFF141229)],
                        ),
                      ),
                      child: const Center(
                        child: Icon(Icons.play_circle_outline,
                            color: Color(0x33FFFFFF), size: 34),
                      ),
                    ),
                    if (v.thumb != null)
                      Image.network(
                        v.thumb!,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => const SizedBox.shrink(),
                      ),
                    Positioned(top: 6, right: 6, child: _badge(v.platform)),
                  ],
                ),
              ),
              Expanded(
                flex: 57,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        v.judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.25,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              _Avatar(
                                  huruf: 'E',
                                  ukuran: 30,
                                  warna: _kEll,
                                  garis: Color(0xCC0A0A0A),
                                  tebalGaris: 1),
                              SizedBox(width: 6),
                              _Avatar(
                                  huruf: 'U',
                                  ukuran: 30,
                                  warna: _kUbill,
                                  garis: Color(0xCC0A0A0A),
                                  tebalGaris: 1),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Container(
                            width: 32,
                            height: 2,
                            decoration: BoxDecoration(
                              color: const Color(0xD9FFFFFF),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String p) {
    Widget isi;
    EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 6, vertical: 2);
    if (p == 'YouTube') {
      isi = const Icon(Icons.play_arrow, size: 14, color: Colors.white);
      pad = const EdgeInsets.symmetric(horizontal: 5, vertical: 1);
    } else if (p == 'Netflix') {
      isi = const Text('NETFLIX',
          style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3));
    } else if (p == 'Disney+') {
      isi = const Text('D+',
          style: TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800));
    } else {
      isi = const Text('prime',
          style: TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800));
    }
    return Container(
      padding: pad,
      decoration: BoxDecoration(
        color: const Color(0xA60A0A0A),
        borderRadius: BorderRadius.circular(6),
      ),
      child: isi,
    );
  }
}

// ───────────────────────── Avatar ─────────────────────────

const _kEll = <Color>[Color(0xFFFF4D8D), Color(0xFFFF9F43)];
const _kUbill = <Color>[Color(0xFF38BDF8), Color(0xFFAA5FFA)];

class _Avatar extends StatelessWidget {
  final String huruf;
  final double ukuran;
  final List<Color> warna;
  final Color? garis;
  final double tebalGaris;

  const _Avatar({
    required this.huruf,
    required this.ukuran,
    required this.warna,
    this.garis,
    this.tebalGaris = 0,
  });

  @override
  Widget build(BuildContext context) {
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
        border: garis == null ? null : Border.all(color: garis!, width: tebalGaris),
      ),
      child: Text(
        huruf,
        style: TextStyle(
          color: Colors.white,
          fontSize: ukuran * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// ───────────────────────── Latar "Ray" ─────────────────────────

class _Drop {
  double x, y, base, vy, vx, wob, wobF, headR;
  int hes = 0;
  int wait;
  final int maxPath;
  final bool blob;
  final List<int> c;
  final List<Offset> path;

  _Drop({
    required this.x,
    required this.y,
    required this.base,
    required this.vx,
    required this.wob,
    required this.wobF,
    required this.headR,
    required this.maxPath,
    required this.blob,
    required this.c,
    required this.wait,
  })  : vy = base,
        path = [Offset(x, y)];
}

class _Bead {
  final double x, y, r, squash, alpha;
  const _Bead(this.x, this.y, this.r, this.squash, this.alpha);
}

class _Trail {
  double x, y, r, life;
  _Trail(this.x, this.y, this.r, this.life);
}

class _Orb {
  final double x, y, r, a, px, py;
  final int cr, cg, cb;
  const _Orb(this.x, this.y, this.r, this.cr, this.cg, this.cb, this.a,
      this.px, this.py);
}

const _orbs = <_Orb>[
  _Orb(45, 110, 200, 215, 110, 28, 0.54, 0.00028, 0.0002),
  _Orb(310, 140, 210, 138, 38, 175, 0.55, -0.00024, 0.00018),
  _Orb(185, 380, 220, 34, 92, 215, 0.48, 0.0002, -0.00022),
  _Orb(75, 650, 215, 198, 102, 32, 0.48, 0.00018, 0.00024),
  _Orb(315, 740, 210, 72, 42, 165, 0.46, -0.0002, -0.00018),
];

class _RayWorld {
  static const double w = 390;
  static const double h = 884;
  static const List<List<int>> warna = [
    [0, 205, 255],
    [255, 125, 35],
    [255, 205, 85],
    [255, 85, 150],
    [170, 95, 250],
  ];

  final math.Random rnd = math.Random(7);
  late final List<_Bead> beads;
  late final List<_Drop> drops;
  final List<_Trail> trails = [];

  _RayWorld() {
    beads = List.generate(115, (_) {
      final r = 0.8 + rnd.nextDouble() * 2.2;
      return _Bead(rnd.nextDouble() * w, rnd.nextDouble() * h, r,
          r > 2.0 ? 0.88 : 0.96, 0.20 + rnd.nextDouble() * 0.36);
    });
    drops = [
      for (var i = 0; i < 15; i++) _make(false, true),
      for (var i = 0; i < 3; i++) _make(true, true),
    ];
    for (var i = 0; i < 190; i++) {
      step();
    }
  }

  _Drop _make(bool blob, bool stagger) {
    final c = blob ? [255, 168, 58] : warna[rnd.nextInt(warna.length)];
    final base = blob
        ? 0.22 + rnd.nextDouble() * 0.16
        : 0.55 + rnd.nextDouble() * 0.95;
    final x = 18 + rnd.nextDouble() * (w - 36);
    final y = stagger
        ? -40 - rnd.nextDouble() * 520
        : -30 - rnd.nextDouble() * 140;
    return _Drop(
      x: x,
      y: y,
      base: base,
      vx: base * (0.04 + rnd.nextDouble() * 0.07),
      wob: rnd.nextDouble() * math.pi * 2,
      wobF: 0.025 + rnd.nextDouble() * 0.03,
      headR: blob ? 8.5 + rnd.nextDouble() * 4.2 : 3.2 + rnd.nextDouble() * 2.3,
      maxPath: blob ? 18 : 26,
      blob: blob,
      c: c,
      wait: stagger ? rnd.nextInt(90) : 0,
    );
  }

  void step() {
    for (var i = 0; i < drops.length; i++) {
      final d = drops[i];
      if (d.wait > 0) {
        d.wait--;
        continue;
      }
      if (d.hes > 0) {
        d.hes--;
        d.vy = d.base * 0.18;
      } else {
        d.vy += (d.base - d.vy) * 0.08;
        if (!d.blob && rnd.nextDouble() < 0.008) {
          d.hes = 12 + rnd.nextInt(22);
        }
      }
      d.wob += d.wobF;
      d.x += d.vx + math.sin(d.wob) * (d.blob ? 0.09 : 0.22);
      d.y += d.vy;
      final last = d.path.last;
      if ((Offset(d.x, d.y) - last).distance >= 4.2) {
        d.path.add(Offset(d.x, d.y));
        if (d.path.length > d.maxPath) d.path.removeAt(0);
      }
      if (!d.blob && d.y > 40 && d.y < h && rnd.nextDouble() < 0.036) {
        trails.add(_Trail(d.x - d.vx * 6, d.y - d.vy * 6,
            0.9 + rnd.nextDouble() * 1.4, 1.0));
        if (trails.length > 56) trails.removeAt(0);
      }
      if (d.path.first.dy > h + 30) {
        drops[i] = _make(d.blob, false);
      }
    }
    for (var i = trails.length - 1; i >= 0; i--) {
      trails[i].life -= 0.0028;
      if (trails[i].life <= 0) trails.removeAt(i);
    }
  }
}

class _RayBackground extends StatefulWidget {
  const _RayBackground();

  @override
  State<_RayBackground> createState() => _RayBackgroundState();
}

class _RayBackgroundState extends State<_RayBackground>
    with SingleTickerProviderStateMixin {
  late final _RayWorld _dunia;
  late final Ticker _ticker;
  final ValueNotifier<double> _waktu = ValueNotifier<double>(0);
  double _terakhir = 0;
  double _sisa = 0;

  @override
  void initState() {
    super.initState();
    _dunia = _RayWorld();
    _ticker = createTicker((d) {
      final ms = d.inMicroseconds / 1000.0;
      _sisa += ms - _terakhir;
      _terakhir = ms;
      if (_sisa > 100) _sisa = 100;
      while (_sisa >= 16.67) {
        _dunia.step();
        _sisa -= 16.67;
      }
      _waktu.value = ms;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _waktu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RayPainter(_dunia, _waktu),
      size: Size.infinite,
    );
  }
}

class _RayPainter extends CustomPainter {
  final _RayWorld dunia;
  final ValueListenable<double> waktu;

  _RayPainter(this.dunia, this.waktu) : super(repaint: waktu);

  void _manik(Canvas c, double x, double y, double r, double alpha, double squash) {
    final ry = r * squash;
    c.drawOval(
      Rect.fromCenter(
          center: Offset(x + 0.6, y + 0.9), width: r * 2.12, height: ry * 2.12),
      Paint()..color = _rgba(0, 0, 0, alpha * 0.45),
    );
    final oval = Rect.fromCenter(center: Offset(x, y), width: r * 2, height: ry * 2);
    c.drawOval(oval, Paint()..color = _rgba(255, 255, 255, alpha * 0.12));
    c.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = _rgba(255, 255, 255, alpha * 0.24),
    );
    final hr = math.max(0.45, r * 0.24);
    c.drawCircle(Offset(x - r * 0.34, y - ry * 0.32), hr,
        Paint()..color = _rgba(255, 255, 255, alpha * 0.72));
  }

  void _tetes(Canvas c, _Drop d) {
    final pts = d.path;
    if (pts.length > 1) {
      for (var j = 1; j < pts.length; j++) {
        final t = j / pts.length;
        final p0 = pts[j - 1];
        final p1 = pts[j];
        final lebar = d.headR * 1.25 * t * t;
        c.drawLine(
          p0,
          p1,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = math.max(0.6, lebar)
            ..color = _rgba(d.c[0], d.c[1], d.c[2], 0.34 * t),
        );
        c.drawLine(
          Offset(p0.dx - lebar * 0.18, p0.dy),
          Offset(p1.dx - lebar * 0.18, p1.dy),
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = math.max(0.4, lebar * 0.35)
            ..color = _rgba(255, 255, 255, 0.16 * t),
        );
      }
    }
    final rx = d.headR * 0.96;
    final ry = d.headR * 1.12;
    final pusat = Offset(d.x, d.y);
    c.drawOval(
      Rect.fromCenter(
          center: Offset(d.x + 1.2, d.y + 1.8),
          width: rx * 2.12,
          height: ry * 2.12),
      Paint()..color = const Color(0x700A0A0A),
    );
    final oval = Rect.fromCenter(center: pusat, width: rx * 2, height: ry * 2);
    c.drawOval(oval, Paint()..color = const Color(0x14FFFFFF));
    c.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0x73080A18),
    );
    final cr = d.c[0], cg = d.c[1], cb = d.c[2];
    c.drawOval(
      oval,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(d.x, d.y + ry * 0.18),
          d.headR * (d.blob ? 1.28 : 1.14),
          [
            _rgba(cr, cg, cb, d.blob ? 0.92 : 0.86),
            _rgba(cr, cg, cb, d.blob ? 0.42 : 0.30),
            _rgba(cr, cg, cb, 0),
          ],
          [0, 0.55, 1],
        ),
    );
    c.drawArc(
      Rect.fromCenter(center: pusat, width: rx * 1.76, height: ry * 1.76),
      0.25 * math.pi,
      0.53 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = d.blob ? 1.4 : 0.95
        ..color = _rgba(cr, cg, cb, 0.65),
    );
    c.save();
    c.translate(d.x - rx * 0.34, d.y - ry * 0.34);
    c.rotate(-0.6);
    c.drawOval(
      Rect.fromCenter(
          center: Offset.zero, width: d.headR * 0.48, height: d.headR * 0.28),
      Paint()..color = const Color(0xE6FFFFFF),
    );
    c.restore();
    c.drawCircle(Offset(d.x - rx * 0.12, d.y - ry * 0.52),
        math.max(0.6, d.headR * 0.08), Paint()..color = const Color(0xA6FFFFFF));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF121438));
    final s = math.max(size.width / _RayWorld.w, size.height / _RayWorld.h);
    canvas.scale(s, s);

    final now = waktu.value;
    final gelombang = math.sin(now * 0.0003) * 0.5 + 0.5;
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _RayWorld.w, _RayWorld.h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(_RayWorld.w * (0.65 + gelombang * 0.35), _RayWorld.h),
          const [Color(0xFF1B1C4B), Color(0xFF2E1854), Color(0xFF121438)],
          const [0, 0.5, 1],
        ),
    );

    for (final o in _orbs) {
      final ox = o.x + math.sin(now * o.px) * 26;
      final oy = o.y + math.cos(now * o.py) * 22;
      canvas.drawCircle(
        Offset(ox, oy),
        o.r,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(ox, oy),
            o.r,
            [_rgba(o.cr, o.cg, o.cb, o.a), _rgba(o.cr, o.cg, o.cb, 0)],
            [0, 1],
          ),
      );
    }

    for (final b in dunia.beads) {
      _manik(canvas, b.x, b.y, b.r, b.alpha, b.squash);
    }
    for (final t in dunia.trails) {
      _manik(canvas, t.x, t.y, t.r, t.life * 0.72, 1);
    }
    for (final d in dunia.drops) {
      if (d.wait > 0) continue;
      _tetes(canvas, d);
    }
  }

  @override
  bool shouldRepaint(covariant _RayPainter old) => false;
}

// ───────────────────────── Bola dunia ─────────────────────────

const _benua = <List<List<double>>>[
  [
    [-130, 55], [-115, 65], [-80, 60], [-65, 45], [-80, 25], [-95, 18],
    [-82, 10], [-78, 8], [-60, 5], [-40, -10], [-45, -25], [-65, -50],
    [-75, -45], [-72, -15], [-85, 8], [-105, 22], [-125, 40]
  ],
  [
    [-10, 36], [5, 45], [25, 55], [40, 52], [38, 38], [28, 32], [32, 12],
    [48, 10], [40, -15], [22, -34], [14, -20], [8, 5], [-15, 12], [-10, 36]
  ],
  [
    [42, 58], [75, 68], [115, 65], [142, 55], [135, 35], [120, 22],
    [105, 10], [98, 5], [104, -6], [115, -8], [128, -4], [118, 12],
    [105, 22], [82, 12], [65, 24], [45, 38]
  ],
  [
    [115, -22], [132, -12], [152, -26], [145, -38], [125, -34], [115, -28]
  ],
];

class _GlobeOverlay extends StatefulWidget {
  final VoidCallback onClose;
  const _GlobeOverlay({required this.onClose});

  @override
  State<_GlobeOverlay> createState() => _GlobeOverlayState();
}

class _GlobeOverlayState extends State<_GlobeOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _sudut = ValueNotifier<double>(1.65);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _sudut.value = 1.65 + d.inMilliseconds / 1000.0 * 0.51;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sudut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onClose,
      child: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            color: const Color(0x800A0A0A),
            padding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0x8C0A0A0A),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: _danger, shape: BoxShape.circle),
                        child: const Text(
                          'ID',
                          style: TextStyle(
                              color: Color(0xFF2A2A2A),
                              fontSize: 9,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Indonesia',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.onClose,
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 256,
                  height: 256,
                  child: CustomPaint(painter: _GlobePainter(_sudut)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlobePainter extends CustomPainter {
  final ValueListenable<double> sudut;
  _GlobePainter(this.sudut) : super(repaint: sudut);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 256, size.height / 256);
    const cx = 128.0, cy = 128.0, r = 104.0;
    const pusat = Offset(cx, cy);

    canvas.drawCircle(
      pusat,
      r * 1.18,
      Paint()
        ..shader = ui.Gradient.radial(
          pusat,
          r * 1.18,
          [_rgba(180, 170, 255, 0.22), _rgba(120, 110, 255, 0)],
          [0.78 / 1.18, 1],
        ),
    );

    canvas.drawCircle(
      pusat,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          pusat,
          r,
          [
            _rgba(255, 255, 255, 0.26),
            _rgba(130, 120, 210, 0.14),
            _rgba(20, 18, 55, 0.42),
          ],
          [0, 0.55, 1],
          TileMode.clamp,
          null,
          Offset(cx - r * 0.28, cy - r * 0.3),
          r * 0.08,
        ),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: pusat, radius: r)));

    final garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = _rgba(255, 255, 255, 0.10);
    for (final lat in [-45.0, 0.0, 45.0]) {
      final y = cy - math.sin(lat * math.pi / 180) * r;
      final rx = math.cos(lat * math.pi / 180) * r;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, y), width: rx * 2, height: rx * 0.36),
        garis,
      );
    }

    const tilt = 0.18;
    final a = sudut.value;
    for (final poly in _benua) {
      final path = Path();
      var terlihat = 0;
      for (var i = 0; i < poly.length; i++) {
        final lon = poly[i][0] * math.pi / 180 + a;
        final lat = poly[i][1] * math.pi / 180;
        final x3 = math.cos(lat) * math.sin(lon);
        final y3 = math.sin(lat) * math.cos(tilt) -
            math.cos(lat) * math.cos(lon) * math.sin(tilt);
        final z3 = math.sin(lat) * math.sin(tilt) +
            math.cos(lat) * math.cos(lon) * math.cos(tilt);
        if (z3 > -0.15) terlihat++;
        final px = cx + x3 * r;
        final py = cy - y3 * r;
        if (i == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      path.close();
      if (terlihat > poly.length * 0.35) {
        canvas.drawPath(path, Paint()..color = _rgba(255, 255, 255, 0.44));
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = _rgba(255, 255, 255, 0.25),
        );
      }
    }
    canvas.restore();

    canvas.drawCircle(
      pusat,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _rgba(255, 255, 255, 0.28),
    );
    canvas.drawCircle(
      pusat,
      10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _rgba(255, 255, 255, 0.88),
    );
    canvas.drawCircle(pusat, 3.2, Paint()..color = _rgba(255, 255, 255, 0.95));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlobePainter old) => false;
}
