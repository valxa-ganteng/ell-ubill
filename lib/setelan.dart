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

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    final foto = (profil['a_foto'] ?? '') as String;
    final nama = (profil['a_nama'] ?? '') as String;
    final ada = foto.isNotEmpty && File(foto).existsSync();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F6F8),
      appBar: AppBar(backgroundColor: const Color(0xFFF6F6F8)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: Colors.white,
            backgroundImage: ada ? FileImage(File(foto)) : null,
            child: ada ? null : const Icon(Icons.person_rounded, size: 40),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(nama.isEmpty ? 'Aku' : nama,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ),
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
          SwitchListTile(
            secondary: const Icon(Icons.location_on_outlined),
            title: const Text('Tampilkan lokasiku',
                style: TextStyle(fontWeight: FontWeight.w600)),
            value: p.getBool('bagiLokasi') ?? false,
            onChanged: (v) async {
              await widget.ubahLokasi(v);
              if (mounted) setState(() {});
            },
          ),
          baris(Icons.layers_outlined, 'Versi aplikasi', () {}, '1.0'),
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
