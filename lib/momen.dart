import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'wishlist.dart';

const _abu = Color(0xFFF6F6F6);
const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

const _hot = [
  ['👄', 'Ke sini, yuk'],
  ['😘', 'Cup'],
  ['🥰', 'Luv u'],
  ['🥺', 'Kangen'],
];

const _interaksi = [
  ['💖', 'Hati Harian'],
  ['👀', 'Lagi apa?'],
  ['😉', 'Luv shot'],
  ['🌶️', 'Pedas'],
  ['🖤', 'Menikmati sendiri'],
  ['💀', 'Kurasa aku tumbang'],
  ['🤤', 'Manja'],
  ['📅', 'Haid'],
  ['🚩', 'Nilai plus'],
  ['🔋', 'Yuk, isi daya'],
  ['🤗', 'Peluk'],
  ['📍', 'Temui aku'],
  ['🥳', 'Hebat'],
  ['😱', 'Hancur'],
  ['📸', 'Ketahuan'],
];

Widget kolase(List<String?> f, int bentuk, [void Function(int)? ketuk]) {
  Widget isi(int i) => GestureDetector(
      onTap: ketuk == null ? null : () => ketuk(i), child: gambar(f[i]));
  if (f.length == 1) return isi(0);
  if (bentuk == 0) {
    return Row(children: [Expanded(child: isi(0)), const SizedBox(width: 3), Expanded(child: isi(1))]);
  }
  if (bentuk == 1) {
    return Column(children: [Expanded(child: isi(0)), const SizedBox(height: 3), Expanded(child: isi(1))]);
  }
  return Stack(fit: StackFit.expand, children: [
    isi(0),
    Positioned(
        top: 12,
        right: 12,
        width: 90,
        height: 120,
        child: ClipRRect(borderRadius: BorderRadius.circular(12), child: isi(1))),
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
        child: ada ? null : Icon(Icons.person_outline_rounded, size: r));
  }

  void pesan(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> status() async {
    final pilih = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (c) {
        Widget grid(List<List<String>> isi) => GridView.count(
              crossAxisCount: 4,
              childAspectRatio: 0.85,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 10),
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final s in isi)
                  InkWell(
                    onTap: () => Navigator.pop(c, s),
                    child: Container(
                      decoration:
                          BoxDecoration(color: _abu, borderRadius: BorderRadius.circular(18)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(s[0], style: const TextStyle(fontSize: 32)),
                        const SizedBox(height: 6),
                        Text(s[1],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12)),
                      ]),
                    ),
                  ),
              ],
            );
        return SizedBox(
          height: MediaQuery.of(c).size.height * 0.85,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              const Expanded(
                  child: Text('Bagaimana perasaanmu?',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              IconButton(
                  onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close_rounded)),
            ]),
            const Text('Status berlaku selama 24 jam'),
            const SizedBox(height: 16),
            const Text('Hot', style: TextStyle(fontWeight: FontWeight.w700)),
            grid(_hot),
            const Text('Interaksi', style: TextStyle(fontWeight: FontWeight.w700)),
            grid(_interaksi),
          ]),
        );
      },
    );
    if (pilih == null || !mounted) return;
    setState(() => data['status'] = {
          'e': pilih[0],
          't': pilih[1],
          'w': DateTime.now().toIso8601String()
        });
    simpan();
  }

  Future<void> tambah(Widget halaman) async {
    final baru = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => halaman));
    if (baru == null || !mounted) return;
    final list = [...post, baru]
      ..sort((a, b) => (b['w'] as String).compareTo(a['w'] as String));
    setState(() => data['post'] = list);
    simpan();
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
    final tempat = post.map((p) => (p['k'] ?? '') as String).where((k) => k.isNotEmpty).toSet();
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Peta Cinta')),
                  body: tempat.isEmpty
                      ? const Center(child: Text('Belum ada tempat'))
                      : ListView(children: [
                          for (final t in tempat)
                            ListTile(
                                leading: const Icon(Icons.place_outlined),
                                title: Text(t),
                                onTap: () => bukaPeta(t)),
                        ]),
                )));
  }

  Widget aksi(IconData ikon, String teks, VoidCallback f) => Expanded(
        child: Card(
          elevation: 0,
          color: _abu,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(children: [
                Icon(ikon, size: 34),
                const SizedBox(height: 8),
                Text(teks, style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );

  Widget suasana() {
    final s = data['status'] as Map?;
    final aktif = s != null &&
        DateTime.now().difference(DateTime.parse(s['w'] as String)).inHours < 24;
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF333333))),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: avatar(20),
        title: Text(aktif ? '${s['e']}  ${s['t']}' : 'Bagikan suasana hatimu!'),
        trailing: const CircleAvatar(
            backgroundColor: Color(0xFF333333),
            child: Icon(Icons.arrow_forward_rounded, color: Colors.white)),
        onTap: status,
      ),
    );
  }

  Widget entri(List<Map<String, dynamic>> list, int i) {
    final p = list[i];
    final w = DateTime.parse(p['w'] as String);
    final sama = i > 0 &&
        (list[i - 1]['w'] as String).substring(0, 10) == (p['w'] as String).substring(0, 10);
    final foto = List<String>.from(p['f'] as List);
    final teks = (p['t'] ?? '') as String;
    final lokasi = (p['k'] ?? '') as String;
    return GestureDetector(
      onLongPress: () => hapus(i),
      child: Stack(children: [
        Positioned(
            left: 22, top: 56, bottom: 0, width: 4, child: CustomPaint(painter: _Titik())),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 48,
            child: sama
                ? null
                : Column(children: [
                    Text('${w.day}',
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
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
                  Text(nama, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 6),
                Text('Memposting ${p['j']} baru'),
                if (teks.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(teks)),
                if (foto.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                          height: 260,
                          width: double.infinity,
                          child: kolase(foto, (p['l'] ?? 0) as int)),
                    ),
                  ),
                if (lokasi.isNotEmpty)
                  ActionChip(
                      avatar: const Icon(Icons.place_outlined, size: 16),
                      label: Text(lokasi),
                      onPressed: () => bukaPeta(lokasi)),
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
      appBar: AppBar(title: const Text('Momen'), centerTitle: true, actions: [
        IconButton(
            onPressed: () => pesan('Segera hadir'),
            icon: const Icon(Icons.notifications_none_rounded)),
      ]),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                aksi(Icons.add_reaction_outlined, 'Status', status),
                aksi(Icons.camera_alt_outlined, 'Bagikan', () => tambah(const BagikanPage())),
                aksi(Icons.auto_stories_outlined, 'Cerita', () => tambah(const CeritaPage())),
              ]),
              const SizedBox(height: 8),
              suasana(),
              Card(
                elevation: 0,
                color: _abu,
                child: ListTile(
                    leading: const Icon(Icons.help_outline_rounded),
                    title: const Text('Pertanyaan harian'),
                    subtitle: const Text('Segera hadir'),
                    onTap: () => pesan('Segera hadir')),
              ),
              const Divider(height: 32),
              Row(children: [
                const Expanded(
                    child: Text('Garis waktu',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                ActionChip(
                    avatar: const Icon(Icons.public_rounded),
                    label: const Text('Peta Cinta'),
                    onPressed: petaCinta),
              ]),
              const SizedBox(height: 16),
              if (list.isEmpty) const Center(child: Text('Belum ada momen')),
              for (var i = 0; i < list.length; i++) entri(list, i),
            ]),
    );
  }
}

class BagikanPage extends StatefulWidget {
  const BagikanPage({super.key});
  @override
  State<BagikanPage> createState() => _BagikanState();
}

class _BagikanState extends State<BagikanPage> {
  bool berdua = false;
  int bentuk = 0;
  int pilih = 0;
  List<String?> foto = [null, null];

  void isi(String? f) {
    if (f == null || !mounted) return;
    setState(() {
      foto[pilih] = f;
      if (berdua) pilih = 1 - pilih;
    });
  }

  Future<void> kamera() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.camera, maxWidth: 1080, imageQuality: 75);
    if (x == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final tujuan = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(x.path).copy(tujuan);
    isi(tujuan);
  }

  Widget mode(String teks, bool nilai) => ChoiceChip(
      label: Text(teks),
      selected: berdua == nilai,
      onSelected: (_) => setState(() {
            berdua = nilai;
            pilih = 0;
          }));

  @override
  Widget build(BuildContext context) {
    final siap = foto[0] != null && (!berdua || foto[1] != null);
    return Scaffold(
      appBar: AppBar(title: const Text('Bagikan'), actions: [
        TextButton(
          onPressed: siap
              ? () => Navigator.pop<Map<String, dynamic>>(context, {
                    'j': 'Share Now',
                    'f': berdua ? [foto[0], foto[1]] : [foto[0]],
                    'l': bentuk,
                    'w': DateTime.now().toIso8601String(),
                  })
              : null,
          child: const Text('Pos'),
        ),
      ]),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: kolase(berdua ? foto : [foto[0]], bentuk,
                    (i) => setState(() => pilih = i)),
              ),
            ),
          ),
          if (berdua) Text('Mengisi foto ${pilih + 1}'),
          Wrap(spacing: 8, children: [mode('Sendiri', false), mode('Berdua', true)]),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              IconButton(
                  onPressed: () async => isi(await ambilFoto()),
                  icon: const Icon(Icons.image_outlined, size: 32)),
              IconButton.filled(
                  onPressed: kamera,
                  iconSize: 40,
                  icon: const Icon(Icons.camera_alt_outlined)),
              const SizedBox(width: 48),
            ]),
          ),
          if (berdua)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, ikon) in [
                (0, Icons.vertical_split_outlined),
                (1, Icons.horizontal_split_outlined),
                (2, Icons.picture_in_picture_outlined),
              ])
                IconButton(
                    isSelected: bentuk == i,
                    onPressed: () => setState(() => bentuk = i),
                    icon: Icon(ikon)),
            ]),
        ]),
      ),
    );
  }
}

class CeritaPage extends StatefulWidget {
  const CeritaPage({super.key});
  @override
  State<CeritaPage> createState() => _CeritaState();
}

class _CeritaState extends State<CeritaPage> {
  String? foto;
  String teks = '';
  String lokasi = '';
  DateTime tanggal = DateTime.now();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cerita baru'), actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: foto == null && teks.trim().isEmpty
                  ? null
                  : () => Navigator.pop<Map<String, dynamic>>(context, {
                        'j': 'Cerita',
                        'f': [if (foto != null) foto],
                        't': teks.trim(),
                        'k': lokasi.trim(),
                        'w': tanggal.toIso8601String(),
                      }),
              child: const Text('Pos'),
            ),
          ),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () async {
                final f = await ambilFoto();
                if (f != null && mounted) setState(() => foto = f);
              },
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(width: 110, height: 110, child: gambar(foto))),
            ),
          ),
          const Divider(height: 32),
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
            onTap: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: tanggal,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now());
              if (d != null && mounted) setState(() => tanggal = d);
            },
          ),
        ]),
      );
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
  bool shouldRepaint(_Titik lama) => false;
}
