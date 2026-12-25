import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'bagikan.dart';
import 'wishlist.dart';

const _abu = Color(0xFFF6F6F6);
const _ungu = Color(0xFF8E6BFF);
const _hitam = Color(0xFF111827);
const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

const _tanya = [
  'Apa hal teraneh yang terjadi hari ini?',
  'Waktunya photo dump hari ini',
];

const _hot = [
  ['👄', 'Ke sini, yuk'],
  ['😘', 'Cup'],
  ['🥰', 'Luv u'],
  ['🥺', 'Kangen'],
];

const _interaksi = [
  ['💖', 'Hati Harian'],
  ['👄', 'Ke sini, yuk'],
  ['👀', 'Lagi apa?'],
  ['🔥', 'Nyalakan…'],
  ['😉', 'Luv shot'],
  ['🌶', 'Pedas'],
  ['🖤', 'Menikmati…'],
  ['💀', 'Kurasa aku…'],
  ['🤤', 'Manja'],
  ['🩸', 'Haid'],
  ['💚', 'Nilai plus'],
  ['😘', 'Cup'],
  ['🔋', 'Yuk, isi daya'],
  ['🥰', 'Luv u'],
  ['🤗', 'Peluk'],
  ['📍', 'Temui aku'],
  ['🥳', 'Hebat'],
  ['😱', 'Hancur'],
  ['📸', 'Ketahuan'],
];

Widget kolase(List<String?> f, int bentuk) {
  Widget isi(int i) => gambar(f[i]);
  if (f.length == 1) return isi(0);
  if (bentuk == 0) {
    return Row(children: [
      Expanded(child: isi(0)),
      const SizedBox(width: 3),
      Expanded(child: isi(1)),
    ]);
  }
  if (bentuk == 1) {
    return Column(children: [
      Expanded(child: isi(0)),
      const SizedBox(height: 3),
      Expanded(child: isi(1)),
    ]);
  }
  return Stack(fit: StackFit.expand, children: [
    isi(0),
    Positioned(
      top: 12,
      right: 12,
      width: 90,
      height: 120,
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: isi(1)),
    ),
  ]);
}

class MomenPage extends StatefulWidget {
  const MomenPage({super.key});
  @override
  State<MomenPage> createState() => _MomenState();
}

class _MomenState extends State<MomenPage> {
  Map<String, dynamic> data = {};
  Map<String, dynamic> profil = {};
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = p;
      data = Map<String, dynamic>.from(jsonDecode(p.getString('momen') ?? '{}'));
      profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    });
  }

  void simpan() {
    prefs?.setString('momen', jsonEncode(data));
  }

  List<Map<String, dynamic>> get post =>
      List<Map<String, dynamic>>.from((data['post'] ?? []) as List);

  String get nama {
    final n = (profil['a_nama'] ?? '') as String;
    return n.isEmpty ? 'Aku' : n;
  }

  Widget avatar(double r) {
    final f = (profil['a_foto'] ?? '') as String;
    final ada = f.isNotEmpty && File(f).existsSync();
    return CircleAvatar(
      radius: r,
      backgroundColor: _abu,
      backgroundImage: ada ? FileImage(File(f)) : null,
      child: ada ? null : Icon(Icons.person_outline_rounded, size: r),
    );
  }

  void pesan(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void terkirim() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.white,
        elevation: 6,
        duration: Duration(seconds: 2),
        margin: EdgeInsets.fromLTRB(50, 0, 50, 30),
        shape: StadiumBorder(),
        content: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('💗', style: TextStyle(fontSize: 20)),
          SizedBox(width: 8),
          Text('Pengiriman berhasil',
              style: TextStyle(color: _hitam, fontWeight: FontWeight.w700)),
        ]),
      ));
  }

  Future<void> status() async {
    final p = (profil['p_nama'] ?? '') as String;
    final pasangan = p.isEmpty ? 'kamu' : p;
    final pilih = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (c) {
        Widget grid(List<List<String>> isi) => GridView.count(
              crossAxisCount: 4,
              childAspectRatio: 0.85,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final s in isi)
                  Material(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.pop(c, s),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(s[0], style: const TextStyle(fontSize: 32)),
                          const SizedBox(height: 6),
                          Text(s[1],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ]),
                      ),
                    ),
                  ),
              ],
            );
        const judul = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _hitam);
        return SizedBox(
          height: MediaQuery.of(c).size.height * 0.85,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text.rich(TextSpan(style: judul, children: [
                  const TextSpan(text: 'Bagaimana perasaan '),
                  TextSpan(text: '$pasangan?', style: const TextStyle(color: _ungu)),
                ])),
              ),
              IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close_rounded)),
            ]),
            const Text('Status berlaku selama 24 jam', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            const Text('Hot', style: TextStyle(fontWeight: FontWeight.w700)),
            grid(_hot),
            const SizedBox(height: 16),
            const Text('Interaksi', style: TextStyle(fontWeight: FontWeight.w700)),
            grid(_interaksi),
          ]),
        );
      },
    );
    if (pilih == null || !mounted) return;

    final kirim = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                  onPressed: () => Navigator.pop(c, false),
                  icon: const Icon(Icons.close_rounded)),
            ),
            Text(pilih[0], style: const TextStyle(fontSize: 96)),
            const SizedBox(height: 8),
            Text(pilih[1],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              avatar(14),
              const SizedBox(width: 8),
              Flexible(child: Text(nama, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 24),
            IconButton.filled(
              style: IconButton.styleFrom(
                  backgroundColor: _ungu,
                  foregroundColor: Colors.white,
                  fixedSize: const Size(64, 64)),
              onPressed: () => Navigator.pop(c, true),
              icon: const Icon(Icons.send_rounded, size: 28),
            ),
          ]),
        ),
      ),
    );
    if (kirim != true || !mounted) return;
    setState(() => data['status'] = {
          'e': pilih[0],
          't': pilih[1],
          'w': DateTime.now().toIso8601String(),
        });
    simpan();
    terkirim();
  }

  Future<void> tambah(Widget halaman) async {
    final baru = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => halaman));
    if (baru == null || !mounted) return;
    final list = [...post, baru]
      ..sort((a, b) => (b['w'] as String).compareTo(a['w'] as String));
    setState(() => data['post'] = list);
    simpan();
    terkirim();
  }

  Future<void> hapus(int i) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus momen ini?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    final list = post..removeAt(i);
    setState(() => data['post'] = list);
    simpan();
  }

  Future<void> bukaPeta(String lokasi) async {
    final ok = await launchUrl(
        Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': lokasi}),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) pesan('Tidak bisa membuka Maps');
  }

  void petaCinta() {
    final tempat = post
        .map((p) => (p['k'] ?? '') as String)
        .where((k) => k.isNotEmpty)
        .toSet();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(title: const Text('Peta Cinta'), centerTitle: true),
          body: tempat.isEmpty
              ? const Center(child: Text('Belum ada tempat'))
              : ListView(children: [
                  for (final t in tempat)
                    ListTile(
                      leading: const Icon(Icons.place_rounded, color: _ungu),
                      title: Text(t),
                      onTap: () => bukaPeta(t),
                    ),
                ]),
        ),
      ),
    );
  }

  Widget kotak(String ikon, String teks, Color warna, VoidCallback f) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Material(
            color: warna,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: f,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(children: [
                  Text(ikon, style: const TextStyle(fontSize: 36)),
                  const SizedBox(height: 8),
                  Text(teks,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: _hitam)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget ajakan() {
    final s = data['status'] as Map?;
    var sisa = Duration.zero;
    if (s != null) {
      sisa = const Duration(hours: 24) -
          DateTime.now().difference(DateTime.parse(s['w'] as String));
    }
    final aktif = sisa > Duration.zero;
    final nomor = DateTime.now().day % _tanya.length;

    void tekan() {
      if (aktif) {
        status();
      } else if (nomor == 0) {
        tambah(CeritaPage(tanya: _tanya[0]));
      } else {
        tambah(const BagikanPage());
      }
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        gradient: const LinearGradient(
            colors: [Color(0xFFFF8FC7), Color(0xFF8E6BFF), Color(0xFF6EC6FF)]),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(38),
        child: InkWell(
          borderRadius: BorderRadius.circular(38),
          onTap: tekan,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              avatar(20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(aktif ? '${s!['e']}  ${s['t']}' : _tanya[nomor],
                      style: const TextStyle(fontWeight: FontWeight.w700, color: _hitam)),
                  if (aktif)
                    Text(
                        sisa.inHours > 0
                            ? 'Berlaku ${sisa.inHours} jam lagi'
                            : 'Berlaku ${sisa.inMinutes} menit lagi',
                        style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ]),
              ),
              const SizedBox(width: 8),
              const CircleAvatar(
                backgroundColor: _ungu,
                child: Icon(Icons.arrow_forward_rounded, color: Colors.white),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget entri(List<Map<String, dynamic>> list, int i) {
    final p = list[i];
    final w = DateTime.parse(p['w'] as String);
    final sama = i > 0 &&
        (list[i - 1]['w'] as String).substring(0, 10) ==
            (p['w'] as String).substring(0, 10);
    final foto = List<String>.from(p['f'] as List);
    final teks = (p['t'] ?? '') as String;
    final lokasi = (p['k'] ?? '') as String;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => hapus(i),
      child: Stack(children: [
        Positioned(
            left: 24,
            top: 60,
            bottom: 0,
            width: 4,
            child: CustomPaint(painter: _Titik())),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 52,
            child: sama
                ? null
                : Column(children: [
                    Text('${w.day}',
                        style: const TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w900, color: _hitam)),
                    Text(_bulan[w.month - 1], style: const TextStyle(color: Colors.grey)),
                  ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  avatar(16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(nama,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text('Memposting ${p['j']} baru',
                    style: const TextStyle(color: Colors.grey)),
                if (teks.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(teks)),
                if (foto.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 260,
                        width: double.infinity,
                        child: kolase(foto, (p['l'] ?? 0) as int),
                      ),
                    ),
                  ),
                if (lokasi.isNotEmpty)
                  ActionChip(
                    avatar: const Icon(Icons.place_rounded, size: 16, color: _ungu),
                    label: Text(lokasi),
                    onPressed: () => bukaPeta(lokasi),
                  ),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = post;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Momen', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        actions: [
          IconButton(
              onPressed: () => pesan('Belum ada interaksi baru'),
              icon: const Icon(Icons.notifications_none_rounded)),
        ],
      ),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                kotak('😊', 'Status', const Color(0xFFFEF9C3), status),
                kotak('📸', 'Bagikan', const Color(0xFFEFF6FF),
                    () => tambah(const BagikanPage())),
                kotak('📖', 'Cerita', const Color(0xFFFCE7F3),
                    () => tambah(const CeritaPage())),
              ]),
              const SizedBox(height: 16),
              ajakan(),
              const SizedBox(height: 28),
              Row(children: [
                const Expanded(
                  child: Text('Garis waktu',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                ActionChip(
                  avatar: const Text('🌍'),
                  label: const Text('Peta Cinta'),
                  shape: const StadiumBorder(),
                  onPressed: petaCinta,
                ),
              ]),
              const SizedBox(height: 16),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                      child: Text('Belum ada momen', style: TextStyle(color: Colors.grey))),
                ),
              for (var i = 0; i < list.length; i++) entri(list, i),
            ]),
    );
  }
}

class CeritaPage extends StatefulWidget {
  final String tanya;
  const CeritaPage({super.key, this.tanya = ''});
  @override
  State<CeritaPage> createState() => _CeritaState();
}

class _CeritaState extends State<CeritaPage> {
  String? foto;
  String teks = '';
  String lokasi = '';
  DateTime tanggal = DateTime.now();

  void pos() {
    Navigator.pop<Map<String, dynamic>>(context, {
      'j': 'Cerita',
      'f': [if (foto != null) foto],
      't': [
        if (widget.tanya.isNotEmpty) widget.tanya,
        if (teks.trim().isNotEmpty) teks.trim(),
      ].join('\n'),
      'k': lokasi.trim(),
      'w': tanggal.toIso8601String(),
    });
  }

  Future<void> pilihFoto() async {
    final f = await ambilFoto();
    if (f != null && mounted) setState(() => foto = f);
  }

  Future<void> pilihTanggal() async {
    final d = await showDatePicker(
        context: context,
        initialDate: tanggal,
        firstDate: DateTime(2000),
        lastDate: DateTime.now());
    if (d == null || !mounted) return;
    final n = DateTime.now();
    setState(() => tanggal = DateTime(d.year, d.month, d.day, n.hour, n.minute));
  }

  @override
  Widget build(BuildContext context) {
    final kosong = foto == null && teks.trim().isEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Cerita baru'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _ungu),
              onPressed: kosong ? null : pos,
              child: const Text('Pos'),
            ),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            onTap: pilihFoto,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 110,
                height: 110,
                color: _abu,
                child: foto == null
                    ? const Icon(Icons.add_rounded, size: 40, color: Colors.grey)
                    : gambar(foto),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.tanya.isNotEmpty)
          Text(widget.tanya,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _ungu)),
        TextField(
          minLines: 7,
          maxLines: null,
          decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Bagikan pemikiran, perasaan, dan momen berkesan Anda..'),
          onChanged: (v) => setState(() => teks = v),
        ),
        const Divider(height: 32),
        TextField(
          decoration: const InputDecoration(
              border: InputBorder.none,
              icon: Icon(Icons.place_outlined),
              hintText: 'Lokasi'),
          onChanged: (v) => lokasi = v,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined),
          title: const Text('Tanggal'),
          trailing: Text('${tanggal.day} ${_bulan[tanggal.month - 1]} ${tanggal.year}  >'),
          onTap: pilihTanggal,
        ),
      ]),
    );
  }
}

class _Titik extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cat = Paint()..color = const Color(0xFFCCCCCC);
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawCircle(Offset(2, y), 1.5, cat);
    }
  }

  @override
  bool shouldRepaint(_Titik oldDelegate) => false;
}
