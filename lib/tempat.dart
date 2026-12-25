import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'lapisan.dart';

const _abu = Color(0xFFF6F6F8);
const _gaya = '''
[
 {"featureType":"landscape","elementType":"geometry","stylers":[{"color":"#f4f5f7"}]},
 {"featureType":"road","elementType":"geometry","stylers":[{"color":"#c6d1de"}]},
 {"featureType":"water","elementType":"geometry","stylers":[{"color":"#9fdcf0"}]}
]
''';

const ikonTempat = <String, List<String>>{
  'bawaan': ['📍', 'Bawaan'],
  'rumah': ['🏠', 'Rumah'],
  'sekolah': ['🏫', 'Sekolah'],
  'kerja': ['🏢', 'Tempat Kerja'],
  'bandara': ['✈️', 'Bandara'],
  'stasiun': ['🚉', 'Stasiun'],
  'super': ['🛒', 'Supermarket'],
  'mini': ['🏪', 'Minimarket'],
  'gym': ['🏋️', 'Gym'],
  'minum': ['🧋', 'Minuman'],
  'kopi': ['☕', 'Kopi'],
  'bar': ['🍸', 'Batang'],
  'resto': ['🍽️', 'Restoran'],
  'pantai': ['🏖️', 'Pantai'],
  'konser': ['🎤', 'Konser'],
  'taman': ['🌳', 'Taman'],
  'museum': ['🏛️', 'Museum'],
  'hiburan': ['🎡', 'Taman Hiburan'],
};

String emojiTempat(Map t) => ikonTempat[t['ik']]?[0] ?? '🏠';

Future<dynamic> _ambil(Uri url) async {
  final h = HttpClient();
  try {
    final r = await h.getUrl(url);
    r.headers.set('User-Agent', 'EllUbill/1.0 (aplikasi pribadi)');
    final j = await r.close();
    return jsonDecode(await j.transform(utf8.decoder).join());
  } finally {
    h.close();
  }
}

class TambahTempatPage extends StatefulWidget {
  final Map<String, dynamic>? lama;
  final LatLng posisi;
  final String alamat;
  final String pasangan;
  const TambahTempatPage({
    super.key,
    this.lama,
    required this.posisi,
    required this.alamat,
    required this.pasangan,
  });
  @override
  State<TambahTempatPage> createState() => _TambahState();
}

class _TambahState extends State<TambahTempatPage> {
  GoogleMapController? map;
  late String nama;
  late String ikon;
  late String alamat;
  late LatLng titik;
  late double radius;
  late bool tiba;
  late bool pergi;

  @override
  void initState() {
    super.initState();
    final x = widget.lama;
    nama = (x?['n'] ?? '').toString();
    ikon = (x?['ik'] ?? 'bawaan').toString();
    alamat = x == null ? widget.alamat : (x['a'] ?? '').toString();
    titik = x != null && x['lat'] is num && x['lng'] is num
        ? LatLng((x['lat'] as num).toDouble(), (x['lng'] as num).toDouble())
        : widget.posisi;
    final r = x?['r'];
    radius = r is num ? r.toDouble() : 200.0;
    tiba = x?['tiba'] != false;
    pergi = x?['pergi'] != false;
  }

  double get zum => 15.5 - math.log(radius / 200) / math.ln2;

  Future<void> pilihIkon() async {
    final k = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (c) => SizedBox(
        height: MediaQuery.of(c).size.height * 0.75,
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Pilih Ikon',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              padding: const EdgeInsets.all(16),
              children: [
                for (final e in ikonTempat.entries)
                  GestureDetector(
                    onTap: () => Navigator.pop(c, e.key),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _abu,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: e.key == ikon ? ungu : _abu, width: 2),
                      ),
                      child: Stack(children: [
                        Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(e.value[0], style: const TextStyle(fontSize: 34)),
                            Text(e.value[1], style: const TextStyle(fontSize: 11)),
                          ]),
                        ),
                        if (e.key == ikon)
                          const Positioned(
                            top: 4,
                            right: 4,
                            child: Icon(Icons.check_circle, color: ungu, size: 18),
                          ),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
    if (k != null && mounted) setState(() => ikon = k);
  }

  Future<void> tandai() async {
    final hasil = await Navigator.push<List<Object>>(
      context,
      MaterialPageRoute(builder: (_) => TandaiPage(awal: titik, alamat: alamat)),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      titik = hasil[0] as LatLng;
      alamat = hasil[1] as String;
    });
    map?.moveCamera(CameraUpdate.newLatLngZoom(titik, zum));
  }

  void simpan() {
    Navigator.pop<Map<String, dynamic>>(context, {
      'n': nama.trim().isEmpty ? (ikonTempat[ikon]?[1] ?? 'Tempat') : nama.trim(),
      'ik': ikon,
      'on': widget.lama?['on'] ?? true,
      'lat': titik.latitude,
      'lng': titik.longitude,
      'a': alamat,
      'r': radius.round(),
      'tiba': tiba,
      'pergi': pergi,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        centerTitle: true,
        title: const Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Menambahkan Tempat',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text('Ditambahkan oleh saya',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
        ]),
        actions: [
          if (widget.lama != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => Navigator.pop<Map<String, dynamic>>(
                  context, {'hapus': true}),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          GestureDetector(
            onTap: pilihIkon,
            child: SizedBox(
              width: 64,
              height: 64,
              child: Stack(children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: _abu, borderRadius: BorderRadius.circular(18)),
                  child: Text(ikonTempat[ikon]?[0] ?? '📍',
                      style: const TextStyle(fontSize: 30)),
                ),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: ungu,
                    child: Icon(Icons.edit, size: 13, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              initialValue: nama,
              decoration: const InputDecoration(hintText: 'Nama tempat'),
              onChanged: (v) => nama = v,
            ),
          ),
        ]),
        const SizedBox(height: 12),
        ListTile(
          tileColor: _abu,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: const Icon(Icons.location_on_rounded, color: ungu),
          title: Text(alamat.isEmpty ? 'Pilih alamat di peta' : alamat,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: tandai,
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 200,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tandai,
              child: AbsorbPointer(
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(target: titik, zoom: zum),
                  style: _gaya,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  myLocationButtonEnabled: false,
                  onMapCreated: (c) => map = c,
                  markers: {
                    Marker(markerId: const MarkerId('t'), position: titik),
                  },
                  circles: {
                    Circle(
                      circleId: const CircleId('r'),
                      center: titik,
                      radius: radius,
                      fillColor: const Color(0x338B6CF6),
                      strokeColor: ungu,
                      strokeWidth: 2,
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text('${radius.round()} m',
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        Slider(
          activeColor: ungu,
          min: 100,
          max: 1000,
          divisions: 18,
          value: radius,
          onChanged: (v) => setState(() => radius = v),
          onChangeEnd: (_) =>
              map?.animateCamera(CameraUpdate.newLatLngZoom(titik, zum)),
        ),
        Text('Beritahu saat ${widget.pasangan} sampai atau pergi',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: ungu,
          title: const Text('Tiba'),
          value: tiba,
          onChanged: (v) => setState(() => tiba = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: ungu,
          title: const Text('Pergi'),
          value: pergi,
          onChanged: (v) => setState(() => pergi = v),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: ungu, minimumSize: const Size.fromHeight(52)),
          onPressed: simpan,
          child: const Text('Simpan'),
        ),
      ]),
    );
  }
}

class TandaiPage extends StatefulWidget {
  final LatLng awal;
  final String alamat;
  const TandaiPage({super.key, required this.awal, required this.alamat});
  @override
  State<TandaiPage> createState() => _TandaiState();
}

class _TandaiState extends State<TandaiPage> {
  GoogleMapController? map;
  late LatLng titik = widget.awal;
  late String alamat = widget.alamat;
  int urutan = 0;

  Future<void> diam() async {
    final n = ++urutan;
    final t = titik;
    setState(() => alamat = 'Mencari alamat...');
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted || n != urutan) return;
    var hasil = '';
    try {
      final j = await _ambil(
          Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '${t.latitude}',
        'lon': '${t.longitude}',
        'accept-language': 'id',
      }));
      hasil = (j['display_name'] ?? '').toString();
    } catch (_) {}
    if (mounted && n == urutan) setState(() => alamat = hasil);
  }

  void pesan(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> cari(String q) async {
    if (q.trim().isEmpty) return;
    try {
      final j = await _ambil(
          Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'limit': '1',
        'q': q.trim(),
        'accept-language': 'id',
      })) as List;
      if (!mounted) return;
      if (j.isEmpty) return pesan('Tempat tidak ditemukan');
      final t = LatLng(double.parse(j[0]['lat'].toString()),
          double.parse(j[0]['lon'].toString()));
      map?.animateCamera(CameraUpdate.newLatLngZoom(t, 17));
    } catch (_) {
      if (mounted) pesan('Belum bisa mencari, cek internet');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tandai posisi'), centerTitle: true),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(target: widget.awal, zoom: 17),
              style: _gaya,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              onMapCreated: (c) => map = c,
              onCameraMoveStarted: () => urutan++,
              onCameraMove: (k) => titik = k.target,
              onCameraIdle: diam,
            ),
            const IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 48),
                  child: Icon(Icons.location_on, size: 48, color: Colors.black),
                ),
              ),
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              TextField(
                textInputAction: TextInputAction.search,
                onSubmitted: cari,
                decoration: InputDecoration(
                  hintText: 'Cari tempat atau alamat',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: _abu,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text(alamat,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: ungu),
                  icon: const Icon(Icons.add_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop<List<Object>>(context, [
                    titik,
                    alamat == 'Mencari alamat...' ? '' : alamat,
                  ]),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
