import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'profil.dart';

class SetelanPage extends StatefulWidget {
  final Future<void> Function(bool) ubahLokasi;
  final VoidCallback ubahTanggal;
  const SetelanPage({super.key, required this.ubahLokasi, required this.ubahTanggal});
  @override
  State<SetelanPage> createState() => _SetelanState();
}

class _SetelanState extends State<SetelanPage> {
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => prefs = p);
  }

  Future<void> aturPin(bool nyala) async {
    if (!nyala) {
      await prefs?.remove('pin');
      if (mounted) setState(() {});
      return;
    }
    var pin = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Buat PIN 4 angka'),
        content: TextField(
          autofocus: true,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          onChanged: (v) => pin = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN harus 4 angka')));
      return;
    }
    await prefs?.setString('pin', pin);
    if (mounted) setState(() {});
  }

  Widget kartu(List<Widget> isi) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(children: isi),
        ),
      );

  Widget baris(IconData ikon, String teks, VoidCallback aksi, [String nilai = '']) => ListTile(
        leading: Icon(ikon),
        title: Text(teks, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(nilai),
          const Icon(Icons.chevron_right_rounded),
        ]),
        onTap: aksi,
      );

  Widget saklar(IconData ikon, String teks, bool nilai, ValueChanged<bool> aksi) =>
      SwitchListTile(
        secondary: Icon(ikon),
        title: Text(teks, style: const TextStyle(fontWeight: FontWeight.w600)),
        value: nilai,
        onChanged: aksi,
      );

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    final foto = (profil['a_foto'] ?? '') as String;
    final nama = (profil['a_nama'] ?? '') as String;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F6F8),
      appBar: AppBar(backgroundColor: const Color(0xFFF6F6F8)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: Colors.white,
            backgroundImage:
                foto.isNotEmpty && File(foto).existsSync() ? FileImage(File(foto)) : null,
            child: foto.isEmpty ? const Icon(Icons.person_rounded, size: 40) : null,
          ),
          const SizedBox(width: 16),
          Text(nama.isEmpty ? 'Aku' : nama,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 20),
        kartu([
          baris(Icons.badge_outlined, 'Profil kita', () async {
            await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => Scaffold(appBar: AppBar(), body: const ProfilPage())));
            if (mounted) setState(() {});
          }),
          baris(Icons.event_outlined, 'Tanggal jadian', widget.ubahTanggal),
        ]),
        kartu([
          saklar(Icons.location_on_outlined, 'Tampilkan lokasiku',
              p.getBool('bagiLokasi') ?? false, (v) async {
            await widget.ubahLokasi(v);
            if (mounted) setState(() {});
          }),
          saklar(Icons.lock_outline_rounded, 'Kata sandi pembukaan aplikasi',
              p.getString('pin') != null, aturPin),
          baris(
              Icons.layers_outlined,
              'Versi aplikasi',
              () {},
              '1.0'),
          baris(Icons.privacy_tip_outlined, 'Privasi & Keamanan', () {
            showDialog(
              context: context,
              builder: (_) => const AlertDialog(
                title: Text('Privasi & Keamanan'),
                content: Text(
                    'Data kalian disimpan di HP ini. Gambar peta diambil dari internet (OpenStreetMap / Esri), jadi penyedia peta bisa tahu daerah yang sedang dibuka.'),
              ),
            );
          }),
        ]),
      ]),
    );
  }
}

class Kunci extends StatefulWidget {
  final Widget child;
  const Kunci({super.key, required this.child});
  @override
  State<Kunci> createState() => _KunciState();
}

class _KunciState extends State<Kunci> {
  SharedPreferences? prefs;
  bool terbuka = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() {
          prefs = p;
          terbuka = p.getString('pin') == null;
        });
      }
    });
  }

  Future<void> lupa() async {
    final d = await showDatePicker(
        context: context,
        helpText: 'Pilih tanggal jadian',
        initialDate: DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime.now());
    final j = DateTime.tryParse(prefs?.getString('jadian') ?? '') ?? DateTime(2025, 12, 20);
    if (d == null || !DateUtils.isSameDay(d, j)) return;
    await prefs?.remove('pin');
    if (mounted) setState(() => terbuka = true);
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) return const Scaffold();
    if (terbuka) return widget.child;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),
          child: Column(children: [
            const Icon(Icons.lock_outline_rounded, size: 48),
            const SizedBox(height: 16),
            TextField(
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Masukkan PIN'),
              onChanged: (v) {
                if (v == prefs?.getString('pin')) setState(() => terbuka = true);
              },
            ),
            TextButton(onPressed: lupa, child: const Text('Lupa PIN?')),
          ]),
        ),
      ),
    );
  }
}
