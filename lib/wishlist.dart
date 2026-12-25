import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _abu = Color(0xFFF6F6F6);

Future<String?> ambilFoto() async {
  final x = await ImagePicker()
      .pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 75);
  if (x == null) return null;
  final dir = await getApplicationDocumentsDirectory();
  final tujuan = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
  await File(x.path).copy(tujuan);
  return tujuan;
}

Widget gambar(String? path) => path != null && File(path).existsSync()
    ? Image.file(File(path), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
    : Container(
        color: _abu,
        width: double.infinity,
        height: double.infinity,
        child: const Icon(Icons.add_photo_alternate_outlined, size: 32, color: Color(0xFF999999)));

Widget bintang(int nilai, [void Function(int)? pilih]) =>
    Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        GestureDetector(
          onTap: pilih == null ? null : () => pilih(i),
          child: Icon(i <= nilai ? Icons.star_rounded : Icons.star_outline_rounded,
              size: pilih == null ? 18 : 36, color: const Color(0xFF333333)),
        ),
    ]);

/// Membaca daftar JSON. Kosong, null, rusak, atau bukan List menghasilkan
/// list kosong. Elemen yang bukan Map dilewati.
List<Map<String, dynamic>> _bacaDaftar(String? raw) {
  if (raw == null || raw.isEmpty) return [];
  try {
    final v = jsonDecode(raw);
    if (v is! List) return [];
    return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  } catch (_) {
    return [];
  }
}

/// Membaca angka dari data JSON. Kalau bukan angka, pakai nilai awal.
int _angka(Object? v, [int awal = 0]) => v is num ? v.toInt() : awal;

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});
  @override
  State<WishlistPage> createState() => _WishlistState();
}

class _WishlistState extends State<WishlistPage> {
  List<Map<String, dynamic>> wish = [];
  SharedPreferences? prefs;
  String saring = 'Semua';

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final wishBaru = _bacaDaftar(p.getString('wish'));
    setState(() {
      prefs = p;
      wish = wishBaru;
    });
  }

  void simpan() {
    prefs?.setString('wish', jsonEncode(wish));
  }

  Future<void> buka(Map<String, dynamic> w) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Detail(
                w: w,
                simpan: simpan,
                hapus: () {
                  wish.remove(w);
                  simpan();
                })));
    if (mounted) setState(() {});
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
    if (hasil == null || hasil.isEmpty) return;
    final baru = <String, dynamic>{'t': hasil, 'ok': false};
    wish.add(baru);
    simpan();
    await buka(baru);
  }

  void acak() {
    final sisa = wish.where((w) => w['ok'] != true).toList();
    if (sisa.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Belum ada yang bisa diacak')));
      return;
    }
    final w = sisa[Random().nextInt(sisa.length)];
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ke sini yuk!'),
        content: Text((w['t'] ?? '').toString(), style: const TextStyle(fontSize: 22)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup')),
          FilledButton(
              onPressed: () {
                Navigator.pop(c);
                buka(w);
              },
              child: const Text('Lihat')),
        ],
      ),
    );
  }

  Widget kartu(Map<String, dynamic> w) => Card(
        elevation: 0,
        color: _abu,
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          onTap: () => buka(w),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 220, child: gambar(w['g'] is String ? w['g'] as String : null)),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((w['t'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                bintang(_angka(w['r'])),
                const SizedBox(height: 4),
                Text(w['ok'] == true ? 'Sudah ke sini' : 'Mau ke sini'),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tampil = wish
        .where((w) => saring == 'Semua' || (saring == 'Sudah') == (w['ok'] == true))
        .toList();
    return Scaffold(
      floatingActionButton:
          FloatingActionButton(onPressed: tambah, child: const Icon(Icons.add_rounded)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final s in ['Semua', 'Mau', 'Sudah'])
              ChoiceChip(
                  label: Text(s),
                  selected: saring == s,
                  onSelected: (_) => setState(() => saring = s)),
            TextButton.icon(
                onPressed: acak,
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('Acak')),
          ]),
        ),
        Expanded(
          child: tampil.isEmpty
              ? const Center(child: Text('Belum ada keinginan. Tekan + untuk menambah.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  children: [for (final w in tampil) kartu(w)],
                ),
        ),
      ]),
    );
  }
}

class Detail extends StatefulWidget {
  final Map<String, dynamic> w;
  final VoidCallback simpan;
  final VoidCallback hapus;
  const Detail({super.key, required this.w, required this.simpan, required this.hapus});
  @override
  State<Detail> createState() => _DetailState();
}

class _DetailState extends State<Detail> {
  Map<String, dynamic> get w => widget.w;

  void ubah(VoidCallback f) {
    setState(f);
    widget.simpan();
  }

  Future<void> bukaLink(String kunci) async {
    final url = RegExp(r'https?://\S+').stringMatch((w[kunci] ?? '').toString());
    var berhasil = false;
    if (url != null) {
      try {
        berhasil = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!berhasil && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Tempel link yang benar dulu')));
    }
  }

  Widget isian(String kunci, String label) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          initialValue: (w[kunci] ?? '').toString(),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          onChanged: (v) {
            w[kunci] = v;
            widget.simpan();
          },
        ),
      );

  Future<void> tanyaHapus() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus keinginan ini?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    widget.hapus();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final momen = w['m'] is List
        ? List<String>.from((w['m'] as List).whereType<String>())
        : <String>[];
    return Scaffold(
      appBar: AppBar(title: Text((w['t'] ?? '').toString()), actions: [
        IconButton(onPressed: tanyaHapus, icon: const Icon(Icons.delete_outline_rounded)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GestureDetector(
          onTap: () async {
            final f = await ambilFoto();
            if (f != null && mounted) ubah(() => w['g'] = f);
          },
          child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                  height: 240,
                  child: gambar(w['g'] is String ? w['g'] as String : null))),
        ),
        isian('link', 'Link TikTok / IG'),
        isian('maps', 'Link Google Maps'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: () => bukaLink('link'),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Buka video')),
          OutlinedButton.icon(
              onPressed: () => bukaLink('maps'),
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Maps')),
        ]),
        const SizedBox(height: 16),
        const Text('Rating'),
        bintang(_angka(w['r']), (n) => ubah(() => w['r'] = n)),
        isian('c', 'Catatan'),
        const SizedBox(height: 16),
        const Text('Momen di sini'),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final f in momen)
              ClipRRect(borderRadius: BorderRadius.circular(12), child: gambar(f)),
            IconButton.outlined(
              onPressed: () async {
                final f = await ambilFoto();
                if (f != null && mounted) ubah(() => w['m'] = [...momen, f]);
              },
              icon: const Icon(Icons.add_a_photo_outlined),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => ubah(() => w['ok'] = w['ok'] != true),
          child: Text(w['ok'] == true ? 'Sudah ke sini' : 'Tandai sudah ke sini'),
        ),
      ]),
    );
  }
}
