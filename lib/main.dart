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

  Widget kita() => Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$hari', style: const TextStyle(fontSize: 96, fontWeight: FontWeight.w800)),
        const Text('hari bersama', style: TextStyle(fontSize: 20)),
        const SizedBox(height: 24),
        TextButton(
            onPressed: pilihTanggal,
            child: Text('Sejak ${jadian.day}/${jadian.month}/${jadian.year}')),
      ]),
    );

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
          : [kita(), const Center(child: Text('Nonton bareng segera hadir')), daftar()][tab],
      floatingActionButton:
          tab == 2 ? FloatingActionButton(onPressed: tambah, child: const Icon(Icons.add)) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.favorite), label: 'Kita'),
          NavigationDestination(icon: Icon(Icons.movie), label: 'Nonton'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Wishlist'),
        ],
      ),
    );

}
