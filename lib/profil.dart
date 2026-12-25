import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main_game.dart';
import 'momen.dart';
import 'wishlist.dart';

const _abu = Color(0xFFF6F6F6);
const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _tgl(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});
  @override
  State<ProfilPage> createState() => _ProfilState();
}

class _ProfilState extends State<ProfilPage> {
  Map<String, dynamic> data = {};
  Map<String, dynamic> momen = {};
  SharedPreferences? prefs;
  DateTime jadian = DateTime(2025, 12, 20);
  int missu = 0;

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
      data = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
      momen = Map<String, dynamic>.from(jsonDecode(p.getString('momen') ?? '{}'));
      jadian = DateTime.tryParse(p.getString('jadian') ?? '') ?? jadian;
      missu = p.getInt('missu') ?? 0;
    });
  }

  List<Map<String, dynamic>> get post =>
      List<Map<String, dynamic>>.from((momen['post'] ?? []) as List);

  int get hari {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day)
            .difference(DateTime.utc(jadian.year, jadian.month, jadian.day))
            .inDays +
        1;
  }

  int get streak {
    final ada = post.map((p) => (p['w'] as String).substring(0, 10)).toSet();
    String kunci(DateTime d) => d.toIso8601String().substring(0, 10);
    final n = DateTime.now();
    var d = DateTime.utc(n.year, n.month, n.day);
    if (!ada.contains(kunci(d))) d = d.subtract(const Duration(days: 1));
    var jumlah = 0;
    while (ada.contains(kunci(d))) {
      jumlah++;
      d = d.subtract(const Duration(days: 1));
    }
    return jumlah;
  }

  void info(String judul, String isi) => showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(judul),
          content: Text(isi),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
        ),
      );

  Future<void> buka(Widget halaman) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => halaman));
    await muat();
  }

  Future<void> ceritaBaru() async {
    final baru = await Navigator.push<Map<String, dynamic>>(
        context, MaterialPageRoute(builder: (_) => const CeritaPage()));
    if (baru == null || !mounted) return;
    await muat();
    final list = [...post, baru]
      ..sort((a, b) => (b['w'] as String).compareTo(a['w'] as String));
    setState(() => momen['post'] = list);
    await prefs?.setString('momen', jsonEncode(momen));
  }

  void kangen() {
    setState(() => missu++);
    prefs?.setInt('missu', missu);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Miss U ♥')));
  }

  Widget orang(String id, String awal) {
    final nama = (data['${id}nama'] ?? '') as String;
    return GestureDetector(
      onTap: () => buka(EditProfil(id: id, judul: awal)),
      child: Column(children: [
        ClipOval(
            child: SizedBox(width: 96, height: 96, child: gambar(data['${id}foto'] as String?))),
        const SizedBox(height: 8),
        Text(nama.isEmpty ? awal : nama,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget kotak(IconData ikon, String judul, String nilai, VoidCallback aksi) => Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: _abu,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(ikon, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(judul, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
              const Spacer(),
              Text(nilai, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  Widget cerita(Map<String, dynamic> p) {
    final foto = List<String>.from(p['f'] as List);
    final teks = (p['t'] ?? '') as String;
    return Card(
      elevation: 0,
      color: _abu,
      child: ListTile(
        leading: foto.isEmpty
            ? const Icon(Icons.auto_stories_outlined)
            : ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(width: 56, height: 56, child: gambar(foto.first))),
        title: Text(teks.isEmpty ? '${p['j']}' : teks, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(_tgl(DateTime.parse(p['w'] as String))),
        onTap: () => buka(const MomenPage()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) return const Center(child: CircularProgressIndicator());
    final list = post;
    final kisah = list.where((p) => p['j'] == 'Cerita').length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        orang('a_', 'Aku'),
        const Icon(Icons.favorite_rounded),
        orang('p_', 'Pasangan'),
      ]),
      const SizedBox(height: 20),
      GridView.count(
        crossAxisCount: 2,
        childAspectRatio: 1.7,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          kotak(Icons.favorite_outline_rounded, 'Bersama selama', '$hari',
              () => info('Bersama selama $hari hari', 'Sejak ${_tgl(jadian)}.\nUbah tanggal di tab Kita.')),
          kotak(Icons.auto_stories_outlined, 'Kisah cinta kalian', '$kisah',
              () => buka(const MomenPage())),
          kotak(Icons.pets_outlined, 'Pet', '1', () => buka(const PetPage())),
          kotak(Icons.volunteer_activism_outlined, 'MissU', '$missu', kangen),
          kotak(Icons.local_fire_department_outlined, 'Streak Cinta', '$streak',
              () => info('Streak Cinta', 'Jumlah hari berturut-turut ada momen baru.')),
        ],
      ),
      const Divider(height: 32),
      const Text('Garis waktu', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Card(
        elevation: 0,
        color: _abu,
        child: ListTile(
          leading: const Icon(Icons.add_rounded),
          title: const Text('Cerita baru'),
          onTap: ceritaBaru,
        ),
      ),
      for (final p in list) cerita(p),
      Card(
        elevation: 0,
        color: _abu,
        child: ListTile(
          leading: const Icon(Icons.mail_outline_rounded),
          title: const Text('Awal cerita kita'),
          subtitle: Text(_tgl(jadian)),
          onTap: () => info('Awal cerita kita', 'Semua dimulai tanggal ${_tgl(jadian)} ♥'),
        ),
      ),
    ]);
  }
}

class EditProfil extends StatefulWidget {
  final String id;
  final String judul;
  const EditProfil({super.key, required this.id, required this.judul});
  @override
  State<EditProfil> createState() => _EditState();
}

class _EditState extends State<EditProfil> {
  Map<String, dynamic> data = {};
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
      data = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    });
  }

  void simpan() {
    prefs?.setString('profil', jsonEncode(data));
  }

  Widget isian(String kunci, String label, IconData ikon) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          initialValue: (data[kunci] ?? '') as String,
          decoration: InputDecoration(
              labelText: label, prefixIcon: Icon(ikon), border: const OutlineInputBorder()),
          onChanged: (v) {
            data[kunci] = v;
            simpan();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final lahir = DateTime.tryParse((data['${id}lahir'] ?? '') as String);
    return Scaffold(
      appBar: AppBar(title: Text(widget.judul)),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final f = await ambilFoto();
                    if (f != null && mounted) {
                      setState(() => data['${id}foto'] = f);
                      simpan();
                    }
                  },
                  child: ClipOval(
                      child: SizedBox(
                          width: 130, height: 130, child: gambar(data['${id}foto'] as String?))),
                ),
              ),
              isian('${id}nama', 'Nama panggilan', Icons.badge_outlined),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.cake_outlined),
                label: Text(lahir == null ? 'Tanggal lahir' : _tgl(lahir)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: lahir ?? DateTime(2005),
                      firstDate: DateTime(1950),
                      lastDate: DateTime.now());
                  if (d != null && mounted) {
                    setState(() => data['${id}lahir'] = d.toIso8601String());
                    simpan();
                  }
                },
              ),
              isian('${id}suka', 'Hal yang disukai', Icons.favorite_outline_rounded),
            ]),
    );
  }
}
