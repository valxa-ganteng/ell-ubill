import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _abu = Color(0xFFF6F6F6);
const _garis = Color(0xFF4A3B32);

class PetPage extends StatefulWidget {
  const PetPage({super.key});
  @override
  State<PetPage> createState() => _PetState();
}

class _PetState extends State<PetPage> with SingleTickerProviderStateMixin {
  late final AnimationController gerak =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  Map<String, dynamic> data = {};
  SharedPreferences? prefs;
  Timer? detak;
  Timer? selesai;
  String? aksi;

  @override
  void initState() {
    super.initState();
    muat();
    detak = Timer.periodic(const Duration(seconds: 30), (_) {
      if (prefs != null) setState(hitung);
    });
  }

  @override
  void dispose() {
    gerak.dispose();
    detak?.cancel();
    selesai?.cancel();
    super.dispose();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = p;
      data = Map<String, dynamic>.from(jsonDecode(p.getString('pet') ?? '{}'));
      hitung();
    });
  }

  double nilai(String k) => (data[k] as num? ?? 80).toDouble();
  void atur(String k, double v) => data[k] = v.clamp(0, 100).toDouble();
  bool get tidur => data['tidur'] == true;
  int get xp => (data['xp'] as num? ?? 0).toInt();
  int get level => 1 + xp ~/ 100;
  String get nama => (data['nama'] ?? 'Mochi') as String;

  void hitung() {
    final kini = DateTime.now();
    final lalu = DateTime.tryParse((data['w'] ?? '') as String) ?? kini;
    final jam = kini.difference(lalu).inSeconds / 3600;
    atur('kenyang', nilai('kenyang') - jam * (tidur ? 2 : 5));
    atur('bersih', nilai('bersih') - jam * 3);
    atur('senang', nilai('senang') - jam * (tidur ? 1 : 4));
    atur('energi', nilai('energi') + jam * (tidur ? 15 : -4));
    data['w'] = kini.toIso8601String();
    simpan();
  }

  void simpan() {
    prefs?.setString('pet', jsonEncode(data));
  }

  void pesan(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  void reaksi(String a) {
    selesai?.cancel();
    setState(() => aksi = a);
    selesai = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => aksi = null);
    });
  }

  void rawat(String kunci, double tambah, String a, String penuh) {
    if (tidur) return pesan('Ssst, $nama lagi tidur');
    hitung();
    if (nilai(kunci) >= 95) return pesan(penuh);
    atur(kunci, nilai(kunci) + tambah);
    data['xp'] = xp + 10;
    simpan();
    reaksi(a);
  }

  Future<void> main_() async {
    if (tidur) return pesan('Ssst, $nama lagi tidur');
    hitung();
    if (nilai('energi') < 15) return pesan('$nama kecapekan, tidurin dulu');
    final skor = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => const TangkapHati()));
    if (skor == null || !mounted) return;
    setState(() {
      atur('senang', nilai('senang') + skor * 3);
      atur('energi', nilai('energi') - 12);
      data['xp'] = xp + skor * 2;
    });
    simpan();
    pesan('$nama senang! Kamu dapat $skor hati');
  }

  void gantiTidur() {
    setState(() {
      hitung();
      data['tidur'] = !tidur;
      aksi = null;
    });
    simpan();
  }

  Future<void> gantiNama() async {
    var baru = nama;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama pet'),
        content: TextFormField(initialValue: nama, autofocus: true, onChanged: (v) => baru = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || baru.trim().isEmpty || !mounted) return;
    setState(() => data['nama'] = baru.trim());
    simpan();
  }

  String get rasa {
    if (tidur) return 'tidur';
    if (aksi != null) return aksi!;
    if (nilai('kenyang') < 30) return 'lapar';
    if (nilai('bersih') < 30) return 'kotor';
    if (nilai('energi') < 30) return 'ngantuk';
    if (nilai('senang') < 30) return 'sedih';
    return 'senang';
  }

  String get kata => switch (rasa) {
        'tidur' => 'Zzz… mimpi indah',
        'makan' => 'Nyam nyam, enak!',
        'mandi' => 'Segeeer!',
        'elus' => 'Hehe, sayang kamu',
        'lapar' => 'Perutku bunyi nih…',
        'kotor' => 'Aku bau, mandiin dong',
        'ngantuk' => 'Hoaam, ngantuk…',
        'sedih' => 'Main sama aku yuk',
        _ => 'Aku happy!',
      };

  Widget batang(IconData ikon, String teks, String kunci) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(ikon, size: 20),
          const SizedBox(width: 8),
          SizedBox(width: 70, child: Text(teks)),
          Expanded(
            child: LinearProgressIndicator(
              value: nilai(kunci) / 100,
              minHeight: 10,
              borderRadius: BorderRadius.circular(10),
              backgroundColor: _abu,
              color: nilai(kunci) < 30 ? const Color(0xFFF28B82) : const Color(0xFF8FD3A8),
            ),
          ),
        ]),
      );

  Widget tombol(IconData ikon, String teks, VoidCallback f) => Expanded(
        child: Card(
          elevation: 0,
          color: _abu,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(children: [Icon(ikon, size: 28), const SizedBox(height: 6), Text(teks)]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tahap = level >= 7 ? 'Dewasa' : (level >= 3 ? 'Anak' : 'Bayi');
    final besar = level >= 7 ? 1.0 : (level >= 3 ? 0.88 : 0.76);
    return Scaffold(
      appBar: AppBar(title: Text(prefs == null ? 'Pet' : nama), centerTitle: true, actions: [
        IconButton(onPressed: gantiNama, icon: const Icon(Icons.edit_outlined)),
      ]),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text('$tahap · Level $level · ${xp % 100}/100 XP'),
                  const SizedBox(height: 8),
                  batang(Icons.restaurant_rounded, 'Kenyang', 'kenyang'),
                  batang(Icons.water_drop_outlined, 'Bersih', 'bersih'),
                  batang(Icons.favorite_outline_rounded, 'Senang', 'senang'),
                  batang(Icons.bolt_rounded, 'Energi', 'energi'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(color: _abu, borderRadius: BorderRadius.circular(20)),
                    child: Text(kata),
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        child: GestureDetector(
                          onTap: () {
                            if (tidur) return;
                            atur('senang', nilai('senang') + 2);
                            simpan();
                            reaksi('elus');
                          },
                          child: Transform.scale(
                            scale: besar,
                            alignment: Alignment.bottomCenter,
                            child: AnimatedBuilder(
                              animation: gerak,
                              builder: (_, __) => CustomPaint(
                                  size: const Size(260, 260), painter: _Mochi(rasa, gerak.value)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(children: [
                    tombol(Icons.restaurant_rounded, 'Makan',
                        () => rawat('kenyang', 25, 'makan', '$nama masih kenyang')),
                    tombol(Icons.bathtub_outlined, 'Mandi',
                        () => rawat('bersih', 40, 'mandi', '$nama masih wangi')),
                    tombol(Icons.sports_esports_outlined, 'Main', main_),
                    tombol(tidur ? Icons.wb_sunny_outlined : Icons.bedtime_outlined,
                        tidur ? 'Bangun' : 'Tidur', gantiTidur),
                  ]),
                ]),
              ),
            ),
    );
  }
}

class _Mochi extends CustomPainter {
  final String rasa;
  final double t;
  _Mochi(this.rasa, this.t);

  void tulis(Canvas c, String s, double x, double y, double besar) {
    final p = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: besar, color: _garis)),
        textDirection: TextDirection.ltr)
      ..layout();
    p.paint(c, Offset(x - p.width / 2, y - p.height / 2));
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 260);
    final naik = math.sin(t * math.pi * 4) * (rasa == 'tidur' ? 2 : 5);
    final garis = Paint()
      ..color = _garis
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Paint isi(int w) => Paint()..color = Color(w);

    c.drawOval(Rect.fromCenter(center: const Offset(130, 238), width: 150 - naik * 3, height: 16),
        isi(0x18000000));
    c.save();
    c.translate(0, naik);

    for (final s in [-1.0, 1.0]) {
      final kuping = Path()
        ..moveTo(130 + s * 80, 110)
        ..quadraticBezierTo(130 + s * 92, 30, 130 + s * 66, 45)
        ..quadraticBezierTo(130 + s * 40, 60, 130 + s * 28, 78);
      c.drawPath(kuping, isi(0xFFFFF4E3));
      c.drawPath(kuping, garis);
      c.drawOval(Rect.fromCenter(center: Offset(130 + s * 65, 70), width: 18, height: 26), isi(0xFFFFCBB8));
    }

    final badan = Path()
      ..moveTo(130, 65)
      ..cubicTo(205, 65, 228, 125, 226, 170)
      ..cubicTo(224, 215, 190, 232, 130, 232)
      ..cubicTo(70, 232, 36, 215, 34, 170)
      ..cubicTo(32, 125, 55, 65, 130, 65)
      ..close();
    c.drawPath(badan, isi(0xFFFFF4E3));
    c.drawPath(badan, garis);

    for (final s in [-1.0, 1.0]) {
      final kaki = Rect.fromCenter(center: Offset(130 + s * 38, 226), width: 40, height: 22);
      c.drawOval(kaki, isi(0xFFFFF4E3));
      c.drawOval(kaki, garis);
      c.drawOval(Rect.fromCenter(center: Offset(130 + s * 66, 165), width: 30, height: 18), isi(0x99FFAE9A));
    }

    final kedip = t > 0.94;
    for (final s in [-1.0, 1.0]) {
      final m = Offset(130 + s * 38, 142);
      if (rasa == 'tidur' || kedip) {
        c.drawArc(Rect.fromCircle(center: m, radius: 11), 0.3, 2.5, false, garis);
      } else if (rasa == 'elus' || rasa == 'makan' || rasa == 'mandi') {
        c.drawArc(Rect.fromCircle(center: m, radius: 11), 3.4, 2.6, false, garis);
      } else if (rasa == 'ngantuk') {
        c.drawLine(m - const Offset(10, 0), m + const Offset(10, 0), garis);
      } else {
        c.drawOval(Rect.fromCenter(center: m, width: 22, height: 28), isi(0xFF3A2D26));
        c.drawCircle(m + const Offset(4, -6), 5, isi(0xFFFFFFFF));
        c.drawCircle(m + const Offset(-4, 6), 2.5, isi(0xFFFFFFFF));
      }
    }

    if (rasa == 'makan') {
      final buka = 8 + math.sin(t * math.pi * 30).abs() * 10;
      c.drawOval(Rect.fromCenter(center: const Offset(130, 172), width: 22, height: buka), isi(0xFFB5524A));
    } else if (rasa == 'sedih' || rasa == 'lapar' || rasa == 'kotor') {
      c.drawArc(Rect.fromCenter(center: const Offset(130, 178), width: 26, height: 18), 3.5, 2.4, false, garis);
    } else {
      for (final x in [122.0, 138.0]) {
        c.drawArc(Rect.fromCircle(center: Offset(x, 165), radius: 8), 0.2, 2.75, false, garis);
      }
    }

    if (rasa == 'sedih') c.drawCircle(Offset(80, 165 + (t * 90) % 20), 5, isi(0xFF9AD0F5));
    if (rasa == 'kotor') {
      for (final o in const [Offset(70, 195), Offset(185, 120), Offset(175, 200), Offset(95, 95)]) {
        c.drawOval(Rect.fromCenter(center: o, width: 22, height: 14), isi(0x808D6E52));
      }
    }
    if (rasa == 'mandi') {
      for (var i = 0; i < 12; i++) {
        final o = Offset(45.0 + (i * 47) % 175, 210 - ((t * 400 + i * 31) % 160));
        c.drawCircle(o, 7.0 + i % 3 * 4, isi(0x99CDEBFF));
        c.drawCircle(o + const Offset(-3, -3), 2, isi(0xFFFFFFFF));
      }
    }
    c.restore();

    final apung = math.sin(t * math.pi * 6) * 6;
    if (rasa == 'tidur') tulis(c, '💤', 215, 60 + apung, 34);
    if (rasa == 'makan') tulis(c, '🍙', 215, 180 + apung, 40);
    if (rasa == 'lapar') tulis(c, '🍙', 220, 60 + apung, 30);
    if (rasa == 'elus') {
      tulis(c, '💗', 45, 60 + apung, 30);
      tulis(c, '💗', 215, 80 - apung, 24);
    }
  }

  @override
  bool shouldRepaint(_Mochi lama) => true;
}

class TangkapHati extends StatefulWidget {
  const TangkapHati({super.key});
  @override
  State<TangkapHati> createState() => _TangkapState();
}

class _TangkapState extends State<TangkapHati> {
  final acak = math.Random();
  Timer? jam;
  int sisa = 20;
  int skor = 0;
  Alignment posisi = Alignment.center;
  bool ada = true;

  @override
  void initState() {
    super.initState();
    jam = Timer.periodic(const Duration(milliseconds: 850), (t) {
      setState(() {
        sisa--;
        ada = true;
        posisi = Alignment(acak.nextDouble() * 2 - 1, acak.nextDouble() * 2 - 1);
      });
      if (sisa <= 0) {
        t.cancel();
        ada = false;
      }
    });
  }

  @override
  void dispose() {
    jam?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tangkap hati'), centerTitle: true),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text('Hati: $skor   Sisa: $sisa', style: const TextStyle(fontSize: 20)),
              Expanded(
                child: sisa <= 0
                    ? Center(
                        child: FilledButton(
                            onPressed: () => Navigator.pop(context, skor),
                            child: Text('Selesai, dapat $skor hati')))
                    : Align(
                        alignment: posisi,
                        child: GestureDetector(
                          onTap: () {
                            if (!ada) return;
                            setState(() {
                              skor++;
                              ada = false;
                            });
                          },
                          child: Text(ada ? '💗' : '✨', style: const TextStyle(fontSize: 56)),
                        ),
                      ),
              ),
            ]),
          ),
        ),
      );
}
