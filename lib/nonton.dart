import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _gelap = Color(0xFF1E1747);
const _kartu = Color(0x40000000);
const _redup = Color(0xB3FFFFFF);

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  String namaA = 'Ell';
  String namaP = 'Ubill';
  String cari = '';
  bool bukaBanner = false;
  CollectionReference<Map<String, dynamic>>? _riwayat;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _aliran;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _riwayat = FirebaseFirestore.instance.collection('riwayat');
      _aliran = _riwayat!
          .orderBy('waktu', descending: true)
          .limit(50)
          .snapshots(includeMetadataChanges: true);
    }
    _muatProfil();
  }

  // Nama diambil dari data yang sama dengan tab Profil
  Future<void> _muatProfil() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonDecode(prefs.getString('profil') ?? '{}');
      if (data is! Map || !mounted) return;
      final a = (data['a_nama'] ?? '').toString().trim();
      final p = (data['p_nama'] ?? '').toString().trim();
      setState(() {
        if (a.isNotEmpty) namaA = a;
        if (p.isNotEmpty) namaP = p;
      });
    } catch (_) {}
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  String? _idYoutube(Uri u) {
    if (u.host.contains('youtu.be') && u.pathSegments.isNotEmpty) {
      return u.pathSegments.first;
    }
    if (!u.host.contains('youtube.com')) return null;
    if (u.queryParameters['v'] != null) return u.queryParameters['v'];
    if (u.pathSegments.length > 1) return u.pathSegments[1];
    return null;
  }

  String _sumber(Uri u) {
    final h = u.host.toLowerCase();
    if (h.contains('youtu')) return 'YouTube';
    if (h.contains('netflix')) return 'Netflix';
    if (h.contains('primevideo')) return 'Prime';
    if (h.contains('disney') || h.contains('hotstar')) return 'Disney+';
    return 'Web';
  }

  Future<void> _buka(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok) _pesan('Link tidak bisa dibuka');
    } catch (_) {
      _pesan('Link tidak bisa dibuka');
    }
  }

  Future<void> _simpan(String link, String judul) async {
    var teks = link.trim();
    if (!teks.startsWith('http')) teks = 'https://$teks';
    final u = Uri.tryParse(teks);
    if (u == null || !u.host.contains('.')) {
      _pesan('Link belum benar');
      return;
    }
    try {
      await _riwayat!.add({
        'judul': judul.trim().isEmpty ? u.host : judul.trim(),
        'link': teks,
        'waktu': Timestamp.now(),
      });
    } catch (_) {
      _pesan('Gagal menyimpan. Cek Firestore dan Rules.');
    }
  }

  Future<void> _tambah() async {
    if (_riwayat == null) {
      _pesan('Firebase belum tersambung');
      return;
    }
    var link = '';
    var judul = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nonton apa?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            decoration: const InputDecoration(labelText: 'Tempel link'),
            keyboardType: TextInputType.url,
            onChanged: (v) => link = v,
          ),
          TextField(
            decoration: const InputDecoration(labelText: 'Judul'),
            onChanged: (v) => judul = v,
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && link.trim().isNotEmpty) await _simpan(link, judul);
  }

  Future<void> _hapus(DocumentReference ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus dari riwayat?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.delete();
    } catch (_) {
      _pesan('Gagal menghapus');
    }
  }

  Widget _cahaya(Alignment posisi, Color warna) => Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: posisi,
              radius: 0.9,
              colors: [warna, warna.withAlpha(0)],
            ),
          ),
        ),
      );

  Widget _inisial(String nama, double r) => CircleAvatar(
        radius: r,
        backgroundColor: const Color(0x33FFFFFF),
        child: Text(nama.characters.first.toUpperCase(),
            style: TextStyle(color: Colors.white, fontSize: r)),
      );

  Widget _item(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final link = (d.data()['link'] ?? '').toString();
    final u = Uri.tryParse(link) ?? Uri();
    final id = _idYoutube(u);
    final kosong = Container(
      color: const Color(0x33000000),
      child: const Icon(Icons.play_arrow_rounded, color: _redup, size: 32),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: _kartu,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _buka(link),
          onLongPress: () => _hapus(d.reference),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 130,
                  height: 74,
                  child: Stack(fit: StackFit.expand, children: [
                    if (id == null)
                      kosong
                    else
                      Image.network(
                        'https://img.youtube.com/vi/$id/mqdefault.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => kosong,
                      ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        color: const Color(0x99000000),
                        child: Text(_sumber(u),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((d.data()['judul'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white)),
                    const SizedBox(height: 8),
                    Row(children: [
                      _inisial(namaA, 10),
                      const SizedBox(width: 4),
                      _inisial(namaP, 10),
                      if (d.metadata.hasPendingWrites) ...const [
                        SizedBox(width: 8),
                        Icon(Icons.cloud_off_outlined, color: _redup, size: 16),
                      ],
                    ]),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _daftar() {
    Widget info(String teks) => Padding(
          padding: const EdgeInsets.all(32),
          child: Text(teks,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _redup)),
        );
    if (_aliran == null) return info('Firebase belum tersambung.');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _aliran,
      builder: (_, s) {
        if (s.hasError) {
          return info(
              'Riwayat belum bisa dibuka. Cek Firestore dan Rules di Firebase.');
        }
        if (!s.hasData) return info('Memuat riwayat...');
        final semua = s.data!.docs
            .where((d) => (d.data()['judul'] ?? '')
                .toString()
                .toLowerCase()
                .contains(cari.toLowerCase()))
            .toList();
        if (semua.isEmpty) {
          return info(cari.isEmpty
              ? 'Belum ada riwayat nonton berdua. Tekan + untuk mulai.'
              : 'Tidak ketemu.');
        }
        return Column(children: semua.map(_item).toList());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: _gelap,
        child: Stack(children: [
          _cahaya(const Alignment(-0.8, -0.7), const Color(0xAA9A5030)),
          _cahaya(const Alignment(0.9, -0.6), const Color(0xAA6A2290)),
          _cahaya(const Alignment(0, 0), const Color(0xAA27429A)),
          _cahaya(const Alignment(-0.6, 0.8), const Color(0xAA8A4535)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
              children: [
                Row(children: [
                  _inisial(namaA, 18),
                  const SizedBox(width: 8),
                  _inisial(namaP, 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('$namaA & $namaP',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => cari = v),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Cari',
                    hintStyle: const TextStyle(color: _redup),
                    prefixIcon: const Icon(Icons.search, color: _redup),
                    filled: true,
                    fillColor: _kartu,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: _kartu,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => setState(() => bukaBanner = !bukaBanner),
                    title: Text(
                        'JAGA ${namaP.toUpperCase()} DAN ${namaA.toUpperCase()} TETAP LANGGENG',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.bold)),
                    subtitle: bukaBanner
                        ? Text(
                            'Ruang nonton $namaA & $namaP. Simpan tontonan kalian di sini.',
                            style: const TextStyle(color: _redup))
                        : null,
                    trailing: Icon(
                        bukaBanner ? Icons.expand_less : Icons.expand_more,
                        color: Colors.white),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Riwayat',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                _daftar(),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              heroTag: 'tambahNonton',
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              shape: const CircleBorder(),
              onPressed: _tambah,
              child: const Icon(Icons.add),
            ),
          ),
        ]),
      ),
    );
  }
}
