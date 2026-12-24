import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'wishlist.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});
  @override
  State<ProfilPage> createState() => _ProfilState();
}

class _ProfilState extends State<ProfilPage> {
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
          key: ValueKey(kunci),
          initialValue: (data[kunci] ?? '') as String,
          decoration: InputDecoration(
              labelText: label,
              prefixIcon: Icon(ikon),
              border: const OutlineInputBorder()),
          onChanged: (v) {
            data[kunci] = v;
            simpan();
          },
        ),
      );

  Widget orang(String id, String judul) {
    final lahir = DateTime.tryParse((data['${id}lahir'] ?? '') as String);
    return Card(
      elevation: 0,
      color: const Color(0xFFF6F6F6),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(judul, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () async {
              final f = await ambilFoto();
              if (f != null && mounted) {
                setState(() => data['${id}foto'] = f);
                simpan();
              }
            },
            child: ClipOval(
              child: SizedBox(
                  width: 110, height: 110, child: gambar(data['${id}foto'] as String?)),
            ),
          ),
          isian('${id}nama', 'Nama panggilan', Icons.badge_outlined),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.cake_outlined),
            label: Text(lahir == null
                ? 'Tanggal lahir'
                : '${lahir.day}/${lahir.month}/${lahir.year}'),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) => prefs == null
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.all(16), children: [
          orang('a_', 'Aku'),
          orang('p_', 'Pasangan'),
        ]);
}
