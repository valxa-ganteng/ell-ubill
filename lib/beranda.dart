import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';
import 'ikon.dart';
import 'setelan.dart';

const _ungu = Color(0xFF8B6CF6);
const _abuMuda = Color(0xFFF7F8FA);
const _petaBiasa = 'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';
const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services';

class BerandaPage extends StatefulWidget {
  final DateTime jadian;
  final int missu;
  final String mood, terdekat;
  final VoidCallback onTanggal, onKangen, onPenting, onLokasi, onMomen, onMain;
  const BerandaPage({
    super.key,
    required this.jadian,
    required this.missu,
    required this.mood,
    required this.terdekat,
    required this.onTanggal,
    required this.onKangen,
    required this.onPenting,
    required this.onLokasi,
    required this.onMomen,
    required this.onMain,
  });
  @override
  State<BerandaPage> createState() => _BerandaState();
}

class _BerandaState extends State<BerandaPage> with SingleTickerProviderStateMixin {
  final map = MapController();
  final panel = ValueNotifier<double>(0.3);
  late final AnimationController gerak =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));
  StreamSubscription<Position>? aliran;
  SharedPreferences? prefs;
  LatLng? posisi;
  double kmj = 0;
  bool siap = false, ikut = true, aktif = false;
  bool satelit = false, tampilKecepatan = true, tampilStatus = true;
  String animasi = '';
  String foto = '';

  static const daftarAnimasi = {'': 'Mati', '❄': 'Salju', '🫧': 'Gelembung', '🌸': 'Sakura', '🤍': 'Hati'};
  static const gaya = {
    '❄': (Icons.ac_unit_rounded, Color(0xFF4FC3F7)),
    '🫧': (Icons.bubble_chart_rounded, Color(0xFFA78BFA)),
    '🌸': (Icons.local_florist_rounded, Color(0xFFFF80AB)),
    '🤍': (Icons.favorite_rounded, Color(0xFFF06BD6)),
  };

  @override
  void initState() {
    super.initState();
    muat();
  }

  @override
  void dispose() {
    aliran?.cancel();
    gerak.dispose();
    panel.dispose();
    super.dispose();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    final lat = p.getDouble('lat'), lng = p.getDouble('lng');
    setState(() {
      prefs = p;
      foto = (profil['a_foto'] ?? '') as String;
      if (lat != null && lng != null) posisi = LatLng(lat, lng);
      satelit = p.getBool('satelit') ?? false;
      tampilKecepatan = p.getBool('tampilKecepatan') ?? true;
      tampilStatus = p.getBool('tampilStatus') ?? true;
      animasi = p.getString('animasi') ?? '';
      aktif = p.getBool('bagiLokasi') ?? false;
    });
    if (animasi.isNotEmpty) gerak.repeat();
    if (aktif) mulai();
  }

  void pesan(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> mulai() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return;
      pesan('Nyalakan GPS dulu, lalu tekan tombol posisi lagi');
      await Geolocator.openLocationSettings();
      return;
    }
    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
    if (izin == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    if (izin == LocationPermission.denied || !mounted) return;
    setState(() => aktif = true);
    prefs?.setBool('bagiLokasi', true);
    await aliran?.cancel();
    if (!mounted) return;
    aliran = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 2),
      ),
    ).listen((p) {
      if (!mounted) return;
      final titik = LatLng(p.latitude, p.longitude);
      final pertama = posisi == null;
      setState(() {
        posisi = titik;
        kmj = p.speed * 3.6 < 2 ? 0 : p.speed * 3.6;
      });
      prefs?.setDouble('lat', p.latitude);
      prefs?.setDouble('lng', p.longitude);
      if (siap && ikut) map.move(titik, pertama ? 17 : map.camera.zoom);
    }, onError: (_) {
      if (mounted) pesan('Lokasi belum terbaca, cek GPS');
    });
  }

  void matikan() {
    aliran?.cancel();
    aliran = null;
    prefs?.setBool('bagiLokasi', false);
    setState(() {
      aktif = false;
      kmj = 0;
    });
  }

  void keSaya() {
    ikut = true;
    if (posisi != null && siap) map.move(posisi!, 17);
    if (aliran == null) mulai();
  }

  int get hari {
    final n = DateTime.now(), j = widget.jadian;
    return DateTime.utc(n.year, n.month, n.day)
            .difference(DateTime.utc(j.year, j.month, j.day))
            .inDays +
        1;
  }

  // ---------- PANEL LAPISAN ----------

  Widget judul(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      );

  Widget wadah(Widget isi) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: _abuMuda, borderRadius: BorderRadius.circular(18)),
        child: isi,
      );

  Widget jenis(String nama, String url, bool dipilih, VoidCallback aksi) => Expanded(
        child: GestureDetector(
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(children: [
              Container(
                height: 64,
                width: double.infinity,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: dipilih ? _ungu : Colors.transparent, width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: Colors.black12)),
                ),
              ),
              const SizedBox(height: 6),
              Text(nama, style: TextStyle(color: dipilih ? _ungu : Colors.black87)),
            ]),
          ),
        ),
      );

  Widget pilihan(String nama, Widget isi, bool dipilih, VoidCallback aksi) => GestureDetector(
        onTap: aksi,
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0FA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: dipilih ? _ungu : Colors.transparent, width: 2),
              ),
              child: Center(child: isi),
            ),
            const SizedBox(height: 6),
            Text(nama,
                style: TextStyle(fontSize: 13, color: dipilih ? _ungu : Colors.black87)),
          ]),
        ),
      );

  Widget contoh(IconData ikon, Color warna) =>
      Stack(alignment: Alignment.center, children: [
        const SizedBox(width: 62, height: 62),
        const Positioned(
          left: 8,
          child: CircleAvatar(
              radius: 15,
              backgroundColor: Colors.white,
              child: Icon(Icons.face_rounded, size: 22, color: Color(0xFFB08968))),
        ),
        Positioned(right: 16, top: 20, child: Icon(ikon, size: 15, color: warna)),
        Positioned(right: 4, top: 12, child: Icon(ikon, size: 11, color: warna.withOpacity(0.7))),
        Positioned(right: 6, bottom: 16, child: Icon(ikon, size: 9, color: warna.withOpacity(0.5))),
      ]);

  void lapisan() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (_, segar) {
        void ubah(VoidCallback f) {
          setState(f);
          segar(() {});
        }

        void pilihPeta(bool v) {
          ubah(() => satelit = v);
          prefs?.setBool('satelit', v);
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  style: IconButton.styleFrom(backgroundColor: _abuMuda),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(c),
                ),
              ),
              judul('Jenis peta'),
              wadah(Row(children: [
                jenis(
                    'Default',
                    'https://a.basemaps.cartocdn.com/rastertiles/voyager/12/3272/2126.png',
                    !satelit,
                    () => pilihPeta(false)),
                jenis('Satelit', '$_esri/World_Imagery/MapServer/tile/12/2126/3272', satelit,
                    () => pilihPeta(true)),
              ])),
              judul('Real-Time'),
              wadah(Row(children: [
                pilihan(
                    'Kecepatan',
                    const Icon(Icons.speed_rounded, color: Color(0xFF22B573), size: 30),
                    tampilKecepatan, () {
                  ubah(() => tampilKecepatan = !tampilKecepatan);
                  prefs?.setBool('tampilKecepatan', tampilKecepatan);
                }),
                pilihan(
                    'Status',
                    const Icon(Icons.emoji_emotions_rounded, color: _ungu, size: 30),
                    tampilStatus, () {
                  ubah(() => tampilStatus = !tampilStatus);
                  prefs?.setBool('tampilStatus', tampilStatus);
                }),
              ])),
              judul('Animasi'),
              wadah(SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final a in daftarAnimasi.entries)
                    pilihan(
                        a.value,
                        a.key.isEmpty
                            ? const Icon(Icons.block_rounded, color: Colors.black38)
                            : contoh(gaya[a.key]!.$1, gaya[a.key]!.$2),
                        animasi == a.key, () {
                      ubah(() => animasi = a.key);
                      prefs?.setString('animasi', a.key);
                      a.key.isEmpty ? gerak.stop() : gerak.repeat();
                    }),
                ]),
              )),
            ]),
          ),
        );
      }),
    );
  }

  // ---------- HALAMAN ----------

  Future<void> setelan() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SetelanPage(
          ubahLokasi: (v) async {
            if (v) {
              await mulai();
            } else {
              matikan();
            }
          },
          ubahTanggal: () => widget.onTanggal(),
        ),
      ),
    );
    if (mounted) await muat();
  }

  Widget bulat(Bentuk bentuk, VoidCallback aksi) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: Colors.black38,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: aksi,
          child: SizedBox(width: 50, height: 50, child: Center(child: IkonPeta(bentuk))),
        ),
      );

  Widget label(String t, [IconData? ikon]) => Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (ikon != null) ...[
            Icon(ikon, size: 16, color: const Color(0xFF22B573)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(t,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  Widget jejak() => AnimatedBuilder(
        animation: gerak,
        builder: (_, __) => Stack(children: [
          for (var i = 0; i < 9; i++)
            Builder(builder: (_) {
              final t = (gerak.value * 6 + i / 9) % 1;
              return Positioned(
                left: 112 + t * 68,
                top: 100 - t * 28 + math.sin(i * 2.3) * 11,
                child: Opacity(
                  opacity: 1 - t,
                  child: Icon(gaya[animasi]!.$1,
                      size: 18 - t * 8,
                      color: gaya[animasi]!.$2,
                      shadows: const [Shadow(color: Colors.white, blurRadius: 6)]),
                ),
              );
            }),
        ]),
      );

  Widget penanda() => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (tampilStatus && widget.mood != 'Mood kamu?') label(widget.mood),
        if (tampilKecepatan && aktif) label('${kmj.round()} km/h', Icons.speed_rounded),
        const SizedBox(height: 2),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFF6F6F6),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
          ),
          child: ClipOval(
            child: foto.isNotEmpty && File(foto).existsSync()
                ? Image.file(File(foto), fit: BoxFit.cover)
                : const Icon(Icons.person_rounded, size: 32),
          ),
        ),
      ]);

  Widget kartuHari() => GestureDetector(
        onTap: widget.onTanggal,
        child: CustomPaint(
          foregroundPainter: _Hiasan(),
          child: Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.fromLTRB(20, 9, 20, 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF3FA95A), width: 4),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Bersama selama', style: TextStyle(fontSize: 14, height: 1.2)),
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: '$hari',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const TextSpan(text: ' hari', style: TextStyle(fontSize: 14)),
              ])),
            ]),
          ),
        ),
      );

  Widget kotak(Widget ikon, String teks, Color warna, VoidCallback aksi) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Material(
            color: warna,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: aksi,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Column(children: [
                  ikon,
                  const SizedBox(height: 10),
                  Text(teks, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget baris(IconData ikon, String teks, VoidCallback aksi) => ListTile(
        leading: Icon(ikon),
        title: Text(teks),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: aksi,
      );

  @override
  Widget build(BuildContext context) {
    if (prefs == null) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(builder: (_, ukuran) {
      final kecil = 28 / ukuran.maxHeight;
      return Stack(children: [
        FlutterMap(
          mapController: map,
          options: MapOptions(
            initialCenter: posisi ?? const LatLng(-2.5, 118),
            initialZoom: posisi == null ? 4 : 17,
            interactionOptions:
                const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onMapReady: () => siap = true,
            onPositionChanged: (_, disentuh) {
              if (disentuh) ikut = false;
            },
          ),
          children: [
            TileLayer(
              key: ValueKey(satelit),
              urlTemplate:
                  satelit ? '$_esri/World_Imagery/MapServer/tile/{z}/{y}/{x}' : _petaBiasa,
              retinaMode: satelit ? false : RetinaMode.isHighDensity(context),
              userAgentPackageName: 'com.valxa.ellubill',
              maxNativeZoom: 18,
            ),
            if (satelit)
              TileLayer(
                urlTemplate:
                    '$_esri/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.valxa.ellubill',
                maxNativeZoom: 18,
              ),
            if (posisi != null)
              MarkerLayer(markers: [
                Marker(
                  point: posisi!,
                  width: 200,
                  height: 220,
                  child: Stack(children: [
                    if (gaya.containsKey(animasi)) Positioned.fill(child: jejak()),
                    Positioned(left: 30, top: 0, width: 140, height: 138, child: penanda()),
                  ]),
                ),
              ]),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bulat(Bentuk.setelan, setelan),
                Expanded(child: Align(heightFactor: 1, child: kartuHari())),
                const SizedBox(width: 50),
              ]),
            ),
          ),
        ),
        ValueListenableBuilder<double>(
          valueListenable: panel,
          builder: (_, besar, __) {
            final bawah = ukuran.maxHeight * besar;
            return Positioned.fill(
              child: Stack(children: [
                if (besar < 0.5) ...[
                  Positioned(
                    right: 12,
                    bottom: bawah + 16,
                    child: Column(children: [
                      bulat(Bentuk.posisi, keSaya),
                      const SizedBox(height: 12),
                      bulat(Bentuk.lapisan, lapisan),
                    ]),
                  ),
                  Positioned(
                    left: 14,
                    bottom: bawah + 16,
                    child: GestureDetector(onTap: widget.onMain, child: const IkonPet()),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: bawah + 2,
                    child: Center(
                      child: Text(satelit ? '© Esri' : '© OpenStreetMap © CARTO',
                          style: TextStyle(
                              fontSize: 10, color: satelit ? Colors.white : Colors.black54)),
                    ),
                  ),
                ],
              ]),
            );
          },
        ),
        NotificationListener<DraggableScrollableNotification>(
          onNotification: (n) {
            panel.value = n.extent;
            return false;
          },
          child: DraggableScrollableSheet(
            initialChildSize: 0.3,
            minChildSize: kecil,
            maxChildSize: 0.85,
            snap: true,
            snapSizes: const [0.3],
            builder: (_, gulung) => Material(
              color: Colors.white,
              elevation: 10,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: ListView(
                controller: gulung,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                          color: Colors.black12, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    kotak(const IkonLokasi(), 'Lokasi', const Color(0xFFD9F2FF), widget.onLokasi),
                    kotak(const IkonMomen(), 'Momen', const Color(0xFFE7E9FF), widget.onMomen),
                    kotak(const IkonMain(), 'Main', const Color(0xFFFFDDF0), widget.onMain),
                  ]),
                  const SizedBox(height: 8),
                  baris(Icons.volunteer_activism_outlined, 'Kangen ${widget.missu}',
                      widget.onKangen),
                  baris(Icons.add_reaction_outlined, widget.mood, widget.onMomen),
                  baris(Icons.event_outlined, widget.terdekat, widget.onPenting),
                ],
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

// Hiasan salju dan daun di atas kartu hari
class _Hiasan extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final salju = Paint()..color = const Color(0xFFD6EEFA);
    final atas = Path()
      ..moveTo(0, 14)
      ..quadraticBezierTo(4, 3, 20, 5)
      ..quadraticBezierTo(s.width * 0.3, 0, s.width * 0.5, 6)
      ..quadraticBezierTo(s.width * 0.75, 0, s.width - 18, 5)
      ..quadraticBezierTo(s.width - 3, 4, s.width, 14)
      ..quadraticBezierTo(s.width * 0.82, 8, s.width * 0.66, 12)
      ..quadraticBezierTo(s.width * 0.45, 8, s.width * 0.28, 12)
      ..quadraticBezierTo(s.width * 0.14, 8, 0, 14)
      ..close();
    canvas.drawPath(atas, salju);

    final daun = Paint()..color = const Color(0xFF2E7D46);
    final x = s.width / 2;
    for (final arah in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(x, 6)
        ..quadraticBezierTo(x + arah * 10, -5, x + arah * 23, 3)
        ..quadraticBezierTo(x + arah * 12, 15, x, 6);
      canvas.drawPath(p, daun);
    }
    final buah = Paint()..color = const Color(0xFFD64545);
    canvas.drawCircle(Offset(x - 4, 7), 4.5, buah);
    canvas.drawCircle(Offset(x + 4, 7), 4.5, buah);
  }

  @override
  bool shouldRepaint(covariant CustomPainter lama) => false;
}
