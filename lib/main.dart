import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        const Icon(Icons.map_outlined, size: 48),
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
              Icon(ikon, size: 32),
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

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  DateTime jadian = DateTime(2025, 12, 20);
  List<Map<String, dynamic>> wish = [];
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      prefs = p;
      jadian = DateTime.tryParse(p.getString('jadian') ?? '') ?? jadian;
      wish = List<Map<String, dynamic>>.from(jsonDecode(p.getString('wish') ?? '[]'));
    });
  }

  void ubah(VoidCallback f) {
    setState(f);
    prefs?.setString('jadian', jadian.toIso8601String());
    prefs?.setString('wish', jsonEncode(wish));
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

  Future<void> tambah() async {
    var teks = '';
    final hasil = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keinginan baru'),
        content: TextField(autofocus: true, onChanged: (v) => teks = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, teks.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (hasil != null && hasil.isNotEmpty) ubah(() => wish.add({'t': hasil, 'ok': false}));
  }

  void buka(String judul, List<Widget> isi) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(
                appBar: AppBar(title: Text(judul)),
                body: ListView(padding: const EdgeInsets.all(16), children: isi),
              )));

  void lokasi() => buka('Lokasi', [
        peta('Peta segera hadir', 280),
        const SizedBox(height: 12),
        baris(Icons.battery_std, 'Baterai pasangan'),
        baris(Icons.speed, 'Kecepatan'),
        baris(Icons.home_outlined, 'Tempat favorit'),
        baris(Icons.history, 'Riwayat lokasi'),
        baris(Icons.bedtime_outlined, 'Laporan tidur'),
        baris(Icons.streetview, 'Tampilan jalan'),
      ]);

  void momen() => buka('Momen', [
        Row(children: [
          tombol(Icons.mood, 'Status'),
          tombol(Icons.camera_alt_outlined, 'Bagikan'),
          tombol(Icons.book_outlined, 'Cerita'),
        ]),
        baris(Icons.help_outline, 'Pertanyaan harian'),
        baris(Icons.timeline, 'Garis waktu'),
        baris(Icons.public, 'Peta Cinta'),
      ]);

  void main_() => buka('Main', [baris(Icons.sports_esports_outlined, 'Permainan')]);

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
          const SizedBox(height: 12),
          Expanded(child: peta('Peta segera hadir')),
          const SizedBox(height: 12),
          Row(children: [
            tombol(Icons.location_on_outlined, 'Lokasi', lokasi),
            tombol(Icons.photo_library_outlined, 'Momen', momen),
            tombol(Icons.sports_esports_outlined, 'Main', main_),
          ]),
        ]),
      );

  Widget profil() => ListView(padding: const EdgeInsets.all(16), children: [
        const CircleAvatar(radius: 52, backgroundColor: abu, child: Icon(Icons.person, size: 52)),
        const SizedBox(height: 16),
        baris(Icons.badge_outlined, 'Nama panggilan'),
        baris(Icons.cake_outlined, 'Tanggal lahir'),
        baris(Icons.favorite_border, 'Hal yang disukai'),
      ]);

  Widget daftar() => wish.isEmpty
      ? const Center(child: Text('Belum ada keinginan. Tekan + untuk menambah.'))
      : ListView(children: [
          for (final w in wish)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: w['ok'] as bool,
              title: Text(w['t'] as String),
              onChanged: (v) => ubah(() => w['ok'] = v),
              secondary: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => ubah(() => wish.remove(w))),
            ),
        ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ell & Ubill')),
        body: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : [kita(), const Center(child: Text('Nonton bareng segera hadir')), daftar(), profil()][tab],
        floatingActionButton:
            tab == 2 ? FloatingActionButton(onPressed: tambah, child: const Icon(Icons.add)) : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.favorite), label: 'Kita'),
            NavigationDestination(icon: Icon(Icons.movie), label: 'Nonton'),
            NavigationDestination(icon: Icon(Icons.checklist), label: 'Wishlist'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
          ],
        ),
      );
}
