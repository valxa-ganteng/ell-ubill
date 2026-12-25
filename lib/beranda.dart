import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ikon.dart';
import 'setelan.dart';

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

  static const daftarAnimasi = {'': 'Mati', '❄️': 'Salju', '🫧': 'Gelembung', '🌸': 'Sakura', '🤍': 'Hati'};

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

  void lembar(Widget Function(void Function(VoidCallback) ubah) isi) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (_, segar) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: isi((f) {
              setState(f);
              segar(() {});
            }),
          ),
        ),
      ),
    );
  }

  Widget judul(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      );

  void lapisan() => lembar((ubah) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        judul('Jenis peta'),
        Wrap(spacing: 8, children: [
          for (final (nilai, nama) in [(false, 'Default'), (true, 'Satelit')])
            ChoiceChip(
              label: Text(nama),
              selected: satelit == nilai,
              onSelected: (_) {
                ubah(() => satelit = nilai);
                prefs?.setBool('satelit', nilai);
              },
            ),
        ]),
        judul('Tampilan'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Kecepatan'),
          value: tampilKecepatan,
          onChanged: (v) {
            ubah(() => tampilKecepatan = v);
            prefs?.setBool('tampilKecepatan', v);
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Status'),
          value: tampilStatus,
          onChanged: (v) {
            ubah(() => tampilStatus = v);
            prefs?.setBool('tampilStatus', v);
          },
        ),
        judul('Animasi'),
        Wrap(spacing: 8, children: [
          for (final a in daftarAnimasi.entries)
            ChoiceChip(
              label: Text('${a.key} ${a.value}'.trim()),
              selected: animasi == a.key,
              onSelected: (_) {
                ubah(() => animasi = a.key);
                prefs?.setString('animasi', a.key);
                a.key.isEmpty ? gerak.stop() : gerak.repeat();
              },
            ),
        ]),
      ]));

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

  Widget label(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        child: Text(t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget penanda() => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (tampilStatus && widget.mood != 'Mood kamu?') label(widget.mood),
        if (tampilKecepatan && aktif) label('${kmj.round()} km/h'),
        const SizedBox(height: 4),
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
              urlTemplate: satelit
                  ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                  : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.valxa.ellubill',
              maxNativeZoom: 18,
            ),
            if (posisi != null)
              MarkerLayer(markers: [
                Marker(
                  point: posisi!,
                  width: 140,
                  height: 220,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(height: 138, child: penanda()),
                  ),
                ),
              ]),
          ],
        ),
        if (animasi.isNotEmpty)
          IgnorePointer(
            child: AnimatedBuilder(
              animation: gerak,
              builder: (_, __) => Stack(children: [
                for (var i = 0; i < 18; i++)
                  Positioned(
                    left: (i * 67) % ukuran.maxWidth,
                    top: ((gerak.value + i * 0.137) % 1) * ukuran.maxHeight,
                    child: Text(animasi, style: TextStyle(fontSize: 10.0 + i % 3 * 4)),
                  ),
              ]),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              bulat(Bentuk.setelan, setelan),
              Expanded(
                child: Center(
                  child: GestureDetector(
                    onTap: widget.onTanggal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFF4CAF64), width: 3),
                        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
                      ),
                      child: Column(children: [
                        const Text('Bersama selama', style: TextStyle(fontSize: 14)),
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: '$hari',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                          const TextSpan(text: ' hari', style: TextStyle(fontSize: 14)),
                        ])),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 50),
            ]),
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
                      child: Text(satelit ? '© Esri' : '© OpenStreetMap',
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
                  baris(Icons.volunteer_activism_outlined, 'Kangen ${widget.missu}', widget.onKangen),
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
