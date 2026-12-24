import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'wishlist.dart';

const _ungu = Color(0xFF8E6BFF);
const _gelap = Color(0xFF212121);
const _kertas = Color(0xFFFDF5FC);
const _warna = [
  Colors.white,
  Colors.black,
  Color(0xFFF591F0),
  Color(0xFFF95757),
  Color(0xFFFFF07A),
  Color(0xFF49C266),
  Color(0xFF6BE4FF),
  Color(0xFFAA5CFF),
];

class _Coret {
  final String jenis;
  final Color warna;
  final List<Offset> titik;
  final String teks;
  _Coret(this.jenis, this.warna, [List<Offset>? t, this.teks = '']) : titik = t ?? [];
}

class BagikanPage extends StatefulWidget {
  const BagikanPage({super.key});
  @override
  State<BagikanPage> createState() => _BagikanState();
}

class _BagikanState extends State<BagikanPage> with WidgetsBindingObserver {
  int mode = 0;
  int bentuk = 0;
  int aktif = 0;
  List<String?> foto = [null, null];

  List<CameraDescription> daftar = [];
  CameraController? kam;
  bool depan = false;
  bool kilat = false;
  bool dua = false;
  bool memulai = false;
  bool sibuk = false;
  String? galat;

  final coret = <_Coret>[];
  final ulang = <_Coret>[];
  Color warna = _warna[3];
  String alat = 'kuas';
  final kunci = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    mulai();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    kam?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.inactive) {
      matikan();
    } else if (s == AppLifecycleState.resumed && kam == null && mode != 2 && galat == null) {
      mulai();
    }
  }

  void matikan() {
    final lama = kam;
    if (lama == null) return;
    setState(() => kam = null);
    lama.dispose();
  }

  Future<void> mulai() async {
    if (memulai) return;
    memulai = true;
    matikan();
    try {
      if (daftar.isEmpty) daftar = await availableCameras();
      final arah = depan ? CameraLensDirection.front : CameraLensDirection.back;
      final pilihan = daftar.firstWhere((c) => c.lensDirection == arah, orElse: () => daftar.first);
      final baru = CameraController(pilihan, ResolutionPreset.high, enableAudio: false);
      await baru.initialize();
      await baru.setFlashMode(FlashMode.off);
      if (!mounted) {
        await baru.dispose();
        return;
      }
      setState(() {
        kam = baru;
        kilat = false;
        dua = false;
        galat = null;
      });
    } catch (e) {
      if (mounted) setState(() => galat = 'Kamera tidak bisa dibuka.\nCek izin kamera, lalu ketuk di sini.');
    } finally {
      memulai = false;
    }
  }

  Future<String> simpanBerkas(String akhiran) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.$akhiran';
  }

  void isi(String f) {
    setState(() {
      foto[aktif] = f;
      if (mode == 1 && foto[1 - aktif] == null) aktif = 1 - aktif;
    });
  }

  Future<void> jepret() async {
    final k = kam;
    if (k == null || sibuk) return;
    sibuk = true;
    try {
      final x = await k.takePicture();
      final tujuan = await simpanBerkas('jpg');
      await File(x.path).copy(tujuan);
      if (mounted) isi(tujuan);
    } catch (e) {
      pesan('Gagal mengambil foto');
    } finally {
      sibuk = false;
    }
  }

  Future<void> galeri() async {
    final f = await ambilFoto();
    if (f != null && mounted) isi(f);
  }

  Future<void> gantiKilat() async {
    final k = kam;
    if (k == null) return;
    try {
      await k.setFlashMode(kilat ? FlashMode.off : FlashMode.always);
      setState(() => kilat = !kilat);
    } catch (e) {
      pesan('Flash tidak tersedia');
    }
  }

  Future<void> gantiZoom() async {
    final k = kam;
    if (k == null) return;
    try {
      await k.setZoomLevel(dua ? 1 : 2);
      setState(() => dua = !dua);
    } catch (e) {
      pesan('Zoom tidak tersedia');
    }
  }

  void pesan(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  void gantiMode(int m) {
    setState(() {
      mode = m;
      foto = [null, null];
      aktif = m == 1 ? 1 : 0;
    });
    if (m == 2) {
      matikan();
    } else if (kam == null) {
      mulai();
    }
  }

  void kirim(List<String?> f) {
    Navigator.pop<Map<String, dynamic>>(context, {
      'j': 'Share Now',
      'f': f,
      'l': bentuk,
      'w': DateTime.now().toIso8601String(),
    });
  }

  Future<void> kirimGambar() async {
    if (coret.isEmpty) {
      pesan('Gambar dulu ya');
      return;
    }
    if (sibuk) return;
    sibuk = true;
    final batas = kunci.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await batas.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final tujuan = await simpanBerkas('png');
    await File(tujuan).writeAsBytes(data!.buffer.asUint8List());
    sibuk = false;
    if (mounted) kirim([tujuan]);
  }

  void tambahCoret(_Coret c) {
    setState(() {
      coret.add(c);
      ulang.clear();
    });
  }

  Future<void> tulis(Offset posisi) async {
    var isiTeks = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tulis teks'),
        content: TextField(autofocus: true, onChanged: (v) => isiTeks = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('OK')),
        ],
      ),
    );
    if (ok == true && isiTeks.trim().isNotEmpty && mounted) {
      tambahCoret(_Coret('teks', warna, [posisi], isiTeks.trim()));
    }
  }

  Future<void> semuaGambar() async {
    final p = await SharedPreferences.getInstance();
    final data = jsonDecode(p.getString('momen') ?? '{}') as Map;
    final semua = <String>[
      for (final m in (data['post'] ?? []) as List) ...List<String>.from(m['f'] as List)
    ];
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: _gelap,
      builder: (_) => semua.isEmpty
          ? const Center(child: Text('Belum ada gambar', style: TextStyle(color: Colors.white)))
          : GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              padding: const EdgeInsets.all(8),
              children: [for (final f in semua) gambar(f)],
            ),
    );
  }

  Widget bulat(IconData ikon, VoidCallback f, {Color latar = Colors.black38, Color isiWarna = Colors.white}) =>
      GestureDetector(
        onTap: f,
        child: CircleAvatar(radius: 22, backgroundColor: latar, child: Icon(ikon, color: isiWarna)),
      );

  Widget tekan(IconData ikon, VoidCallback? f, [double besar = 34]) => IconButton(
      onPressed: f,
      iconSize: besar,
      color: Colors.white,
      disabledColor: Colors.white38,
      icon: Icon(ikon));

  Widget tombolKirim(VoidCallback f) => GestureDetector(
        onTap: f,
        child: const CircleAvatar(
            radius: 44, backgroundColor: _ungu, child: Icon(Icons.send_outlined, size: 34, color: Colors.white)),
      );

  Widget langsung() {
    if (galat != null) {
      return GestureDetector(
        onTap: () {
          galat = null;
          mulai();
        },
        child: ColoredBox(
          color: _gelap,
          child: Center(
              child: Text(galat!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))),
        ),
      );
    }
    final k = kam;
    if (k == null) {
      return const ColoredBox(color: _gelap, child: Center(child: CircularProgressIndicator(color: _ungu)));
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: k.value.previewSize!.height,
          height: k.value.previewSize!.width,
          child: CameraPreview(k),
        ),
      ),
    );
  }

  Widget petak(int i) {
    if (foto[i] != null) {
      return GestureDetector(
        onTap: () => setState(() {
          foto[i] = null;
          aktif = i;
        }),
        child: SizedBox.expand(child: gambar(foto[i])),
      );
    }
    if (i == aktif) return SizedBox.expand(child: langsung());
    return GestureDetector(
      onTap: () => setState(() => aktif = i),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFDCCBFF), Colors.white, Color(0xFFFFC8EA)]),
        ),
        child: const Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.swap_horiz_rounded, size: 44, color: Color(0xFFD98BE0)),
              Text('Klik untuk ganti', style: TextStyle(fontSize: 18, color: Color(0xFFCC8FCB))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget bingkai() {
    if (mode == 0) return petak(0);
    if (bentuk == 0) return Row(children: [Expanded(child: petak(0)), Expanded(child: petak(1))]);
    if (bentuk == 1) return Column(children: [Expanded(child: petak(0)), Expanded(child: petak(1))]);
    return Stack(fit: StackFit.expand, children: [
      petak(0),
      Positioned(
        top: 16,
        right: 16,
        width: 110,
        height: 150,
        child: ClipRRect(borderRadius: BorderRadius.circular(14), child: petak(1)),
      ),
    ]);
  }

  Widget kanvas() => Stack(fit: StackFit.expand, children: [
        GestureDetector(
          onTapUp: alat == 'teks' ? (d) => tulis(d.localPosition) : null,
          onPanStart: alat == 'kuas' ? (d) => tambahCoret(_Coret('garis', warna, [d.localPosition])) : null,
          onPanUpdate: alat == 'kuas' ? (d) => setState(() => coret.last.titik.add(d.localPosition)) : null,
          child: RepaintBoundary(
            key: kunci,
            child: CustomPaint(painter: _Pelukis(coret), size: Size.infinite),
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          child: Column(children: [
            for (final (nama, ikon) in [
              ('isi', Icons.format_color_fill_rounded),
              ('kuas', Icons.gesture_rounded),
              ('teks', Icons.title_rounded),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: bulat(ikon, () {
                  if (nama == 'isi') {
                    tambahCoret(_Coret('isi', warna));
                  } else {
                    setState(() => alat = nama);
                  }
                }, latar: alat == nama ? Colors.white : Colors.black26, isiWarna: alat == nama ? _ungu : Colors.white),
              ),
          ]),
        ),
      ]);

  Widget pilihanMode() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: _gelap, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, teks) in [(0, 'Sendiri'), (1, 'Berdua'), (2, 'Gambar')])
            GestureDetector(
              onTap: () => gantiMode(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                    color: mode == i ? const Color(0xFF383838) : Colors.transparent,
                    borderRadius: BorderRadius.circular(30)),
                child: Text(teks,
                    style: TextStyle(
                        color: mode == i ? Colors.white : Colors.grey,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      );

  Widget kendali() {
    final siap = foto[0] != null && (mode == 0 || foto[1] != null);
    if (mode == 2) {
      return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        tekan(Icons.close_rounded, () => setState(() {
              coret.clear();
              ulang.clear();
            }), 40),
        tombolKirim(kirimGambar),
        tekan(Icons.check_rounded, kirimGambar, 40),
      ]);
    }
    if (siap) {
      return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        tekan(Icons.close_rounded, () => setState(() {
              foto = [null, null];
              aktif = mode == 1 ? 1 : 0;
            }), 40),
        tombolKirim(() => kirim(mode == 0 ? [foto[0]] : [foto[0], foto[1]])),
        const SizedBox(width: 56),
      ]);
    }
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      tekan(Icons.image_outlined, galeri),
      GestureDetector(
        onTap: jepret,
        child: Container(
          width: 88,
          height: 88,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _ungu, width: 4)),
          child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
        ),
      ),
      tekan(Icons.cached_rounded, () {
        depan = !depan;
        mulai();
      }),
    ]);
  }

  Widget bawah() {
    if (mode == 0) {
      return TextButton.icon(
        onPressed: semuaGambar,
        icon: const Icon(Icons.photo_library_outlined, color: Colors.white70),
        label: const Text('Semua gambar', style: TextStyle(color: Colors.white70, fontSize: 16)),
      );
    }
    if (mode == 1) {
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final (i, ikon) in [
          (0, Icons.vertical_split_outlined),
          (1, Icons.horizontal_split_outlined),
          (2, Icons.picture_in_picture_outlined),
        ])
          IconButton(
              onPressed: () => setState(() => bentuk = i),
              iconSize: 34,
              color: bentuk == i ? _ungu : Colors.grey,
              icon: Icon(ikon)),
      ]);
    }
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final w in _warna)
        GestureDetector(
          onTap: () => setState(() => warna = w),
          child: Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: warna == w ? Colors.white : Colors.white30, width: 2)),
            child: DecoratedBox(decoration: BoxDecoration(color: w, shape: BoxShape.circle)),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                tekan(Icons.arrow_back_ios_new_rounded, () => Navigator.pop(context), 24),
                Expanded(
                  child: mode != 2
                      ? const SizedBox()
                      : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          tekan(
                              Icons.undo_rounded,
                              coret.isEmpty ? null : () => setState(() => ulang.add(coret.removeLast())),
                              28),
                          const SizedBox(width: 24),
                          tekan(
                              Icons.redo_rounded,
                              ulang.isEmpty ? null : () => setState(() => coret.add(ulang.removeLast())),
                              28),
                        ]),
                ),
                if (mode == 1)
                  tekan(Icons.help_outline_rounded,
                      () => pesan('Ketuk kotak untuk ganti, ketuk foto untuk ulang'), 28)
                else
                  const SizedBox(width: 44),
              ]),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(48),
                child: mode == 2
                    ? kanvas()
                    : Stack(fit: StackFit.expand, children: [
                        bingkai(),
                        Positioned(
                          bottom: 16,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: GestureDetector(
                              onTap: gantiZoom,
                              child: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: Colors.black38,
                                  child: Text(dua ? '2x' : '1x', style: const TextStyle(color: Colors.white))),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 16,
                          right: 20,
                          child: bulat(kilat ? Icons.flash_on_rounded : Icons.flash_off_rounded, gantiKilat),
                        ),
                      ]),
              ),
            ),
            const SizedBox(height: 16),
            if (mode == 2) bawah() else pilihanMode(),
            const SizedBox(height: 16),
            kendali(),
            const SizedBox(height: 12),
            SizedBox(height: 56, child: mode == 2 ? null : bawah()),
          ]),
        ),
      );
}

class _Pelukis extends CustomPainter {
  final List<_Coret> coret;
  _Pelukis(this.coret);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _kertas);
    for (final c in coret) {
      if (c.jenis == 'isi') {
        canvas.drawRect(Offset.zero & size, Paint()..color = c.warna);
      } else if (c.jenis == 'teks') {
        final t = TextPainter(
          text: TextSpan(
              text: c.teks, style: TextStyle(color: c.warna, fontSize: 28, fontWeight: FontWeight.w800)),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width);
        t.paint(canvas, c.titik.first - Offset(t.width / 2, t.height / 2));
      } else {
        final cat = Paint()
          ..color = c.warna
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final jalur = Path()..moveTo(c.titik.first.dx, c.titik.first.dy);
        for (final p in c.titik) {
          jalur.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(jalur, cat);
      }
    }
  }

  @override
  bool shouldRepaint(_Pelukis lama) => true;
}
