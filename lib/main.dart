import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'lokasi.dart';
import 'momen.dart';
import 'profil.dart';
import 'wishlist.dart';

void main() => runApp(MaterialApp(
      title: 'Ell & Ubill',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF333333),
          dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
          primary: const Color(0xFF333333),
          surface: Colors.white,
          onSurface: const Color(0xFF222222),
          surfaceContainerHigh: Colors.white,
          surfaceTint: Colors.transparent,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, scrolledUnderElevation: 0),
        navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Colors.white, indicatorColor: Color(0xFFEEEEEE)),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: Color(0xFF333333), foregroundColor: Colors.white),
      ),
      home: const Home(),
    ));

const abu = Color(0xFFF6F6F6);

Widget peta(String teks, [double? tinggi]) => Container(
      height: tinggi,
      width: double.infinity,
      decoration: BoxDecoration(color: abu, borderRadius: BorderRadius.circular(24)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.map_outlined, size: 40),
        const SizedBox(height: 8),
        Text(teks),
      ]),
    );

Widget tombol(IconData ikon, String teks, [VoidCallback? aksi]) => Expanded(
      child: Card(
        elevation: 0,
        color: abu,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [
              Icon(ikon, size: 28),
              const SizedBox(height: 8),
              Text(teks),
            ]),
          ),
        ),
      ),
    );

Widget baris(IconData ikon, String judul, [String isi = 'Segera hadir']) => Card(
      elevation: 0,
      color: abu,
      child: ListTile(leading: Icon(ikon), title: Text(judul), subtitle: Text(isi)),
    );

int sisaHari(DateTime t) {
  final n = DateTime.now();
  final kini = DateTime.utc(n.year, n.month, n.day);
  var d = DateTime.utc(n.year, t.month, t.day);
  if (d.isBefore(kini)) d = DateTime.utc(n.year + 1, t.month, t.day);
  return d.difference(kini).inDays;
}

String teksSisa(int s) => s == 0 ? 'Hari ini' : '$s hari lagi';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  DateTime jadian = DateTime(2025, 12, 20);
  SharedPreferences? prefs;
  Map<String, dynamic> profil = {};
  Map<String, dynamic> momenData = {};
  List<Map<String, dynamic>> penting = [];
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
      jadian = DateTime.tryParse(p.getString('jadian') ?? '') ?? jadian;
      profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
      momenData = Map<String, dynamic>.from(jsonDecode(p.getString('momen') ?? '{}'));
      penting = List<Map<String, dynamic>>.from(jsonDecode(p.getString('penting') ?? '[]'));
      missu = p.getInt('missu') ?? 0;
    });
  }

  void ubah(VoidCallback f) {
    setState(f);
    prefs?.setString('jadian', jadian.toIso8601String());
  }

  int get hari {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day)
        .difference(DateTime.utc(jadian.year, jadian.month, jadian.day))
        .inDays;
  }

  Future<void> pilihTanggal() async {
    final d = await showDatePicker(
        context: context, initialDate: jadian, firstDate: DateTime(2000), lastDate: DateTime.now());
    if (d != null) ubah(() => jadian = d);
  }

  Future<void> ke(Widget halaman) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => halaman));
    await muat();
  }

  void buka(String judul, List<Widget> isi) => ke(Scaffold(
        appBar: AppBar(title: Text(judul)),
        body: ListView(padding: const EdgeInsets.all(16), children: isi),
      ));

  void lokasi() => ke(const LokasiPage());

  void momen() => ke(const MomenPage());

  void main_() => buka('Main', [baris(Icons.sports_esports_outlined, 'Permainan')]);

  void kangen() {
    setState(() => missu++);
    prefs?.setInt('missu', missu);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Miss U ♥')));
  }

  String get mood {
    final s = momenData['status'] as Map?;
    if (s == null ||
        DateTime.now().difference(DateTime.parse(s['w'] as String)).inHours >= 24) {
      return 'Mood kamu?';
    }
    return '${s['e']} ${s['t']}';
  }

  String get terdekat {
    final semua = <MapEntry<String, int>>[MapEntry('Anniversary', sisaHari(jadian))];
    for (final (id, awal) in [('a_', 'aku'), ('p_', 'pasangan')]) {
      final t = DateTime.tryParse((profil['${id}lahir'] ?? '') as String);
      final nama = (profil['${id}nama'] ?? '') as String;
      if (t != null) semua.add(MapEntry('Ultah ${nama.isEmpty ? awal : nama}', sisaHari(t)));
    }
    for (final p in penting) {
      semua.add(MapEntry(p['n'] as String, sisaHari(DateTime.parse(p['t'] as String))));
    }
    semua.sort((a, b) => a.value.compareTo(b.value));
    return '${semua.first.key}: ${teksSisa(semua.first.value)}';
  }

  Widget pil(IconData ikon, String teks, VoidCallback aksi) => ActionChip(
        avatar: Icon(ikon, size: 18),
        label: Text(teks),
        backgroundColor: abu,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        onPressed: aksi,
      );

  Widget kita() => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          TextButton(
            onPressed: pilihTanggal,
            child: Column(children: [
              const Text('Bersama selama'),
              Text('$hari hari', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
              Text('Sejak ${jadian.day}/${jadian.month}/${jadian.year}'),
            ]),
          ),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            pil(Icons.volunteer_activism_outlined, 'Kangen $missu', kangen),
            pil(Icons.add_reaction_outlined, mood, momen),
            pil(Icons.event_outlined, terdekat, () => ke(const TanggalPage())),
          ]),
          const SizedBox(height: 8),
          Expanded(child: peta('Peta segera hadir')),
          const SizedBox(height: 12),
          Row(children: [
            tombol(Icons.location_on_outlined, 'Lokasi', lokasi),
            tombol(Icons.photo_library_outlined, 'Momen', momen),
            tombol(Icons.sports_esports_outlined, 'Main', main_),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ell & Ubill')),
        body: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : [
                kita(),
                const Center(child: Text('Nonton bareng segera hadir')),
                const WishlistPage(),
                const ProfilPage(),
              ][tab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            muat();
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.favorite_outline_rounded), label: 'Kita'),
            NavigationDestination(icon: Icon(Icons.movie_outlined), label: 'Nonton'),
            NavigationDestination(icon: Icon(Icons.bookmark_border_rounded), label: 'Wishlist'),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), label: 'Profil'),
          ],
        ),
      );
}

class TanggalPage extends StatefulWidget {
  const TanggalPage({super.key});
  @override
  State<TanggalPage> createState() => _TanggalState();
}

class _TanggalState extends State<TanggalPage> {
  List<Map<String, dynamic>> daftar = [];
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
      daftar = List<Map<String, dynamic>>.from(jsonDecode(p.getString('penting') ?? '[]'));
    });
  }

  void simpan() {
    prefs?.setString('penting', jsonEncode(daftar));
  }

  Future<void> tambah() async {
    var nama = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama tanggal'),
        content: TextField(autofocus: true, onChanged: (v) => nama = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Lanjut')),
        ],
      ),
    );
    if (ok != true || nama.trim().isEmpty || !mounted) return;
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d == null || !mounted) return;
    setState(() => daftar.add({'n': nama.trim(), 't': d.toIso8601String()}));
    simpan();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tanggal penting')),
        floatingActionButton: FloatingActionButton(onPressed: tambah, child: const Icon(Icons.add)),
        body: daftar.isEmpty
            ? const Center(child: Text('Tekan + untuk tambah tanggal'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final p in daftar)
                  Card(
                    elevation: 0,
                    color: abu,
                    child: ListTile(
                      leading: const Icon(Icons.event_outlined),
                      title: Text(p['n'] as String),
                      subtitle: Text(teksSisa(sisaHari(DateTime.parse(p['t'] as String)))),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () {
                          setState(() => daftar.remove(p));
                          simpan();
                        },
                      ),
                    ),
                  ),
              ]),
      );
}
