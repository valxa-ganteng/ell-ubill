import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ikon.dart' hide ungu;
import 'lapisan.dart';
import 'setelan.dart';
import 'lokasi.dart';
import 'package:firebase_database/firebase_database.dart';

const _gayaPeta = '''
[
 {"featureType":"landscape","elementType":"geometry","stylers":[{"color":"#f4f5f7"}]},
 {"featureType":"landscape.man_made","elementType":"geometry.stroke","stylers":[{"color":"#d5dbe3"}]},
 {"featureType":"road","elementType":"geometry","stylers":[{"color":"#c6d1de"}]},
 {"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#5b6b80"}]},
 {"featureType":"water","elementType":"geometry","stylers":[{"color":"#9fdcf0"}]}
]
''';

/// Membaca string JSON menjadi Map. Kosong, null, rusak, atau bukan Map
/// menghasilkan Map kosong supaya aplikasi tidak crash.
Map<String, dynamic> _bacaMap(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final v = jsonDecode(raw);
    return v is Map ? Map<String, dynamic>.from(v) : {};
  } catch (_) {
    return {};
  }
}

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

class _BerandaState extends State<BerandaPage> with TickerProviderStateMixin {
  GoogleMapController? map;
  final kamera = ValueNotifier<CameraPosition>(
      const CameraPosition(target: LatLng(-2.5, 118), zoom: 4));
  final panel = ValueNotifier<double>(0.3);
  late final AnimationController gerak =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));
  late final AnimationController denyut = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();
  StreamSubscription<Position>? aliran;
  SharedPreferences? prefs;
  LatLng? posisi;
  double kmj = 0;
  bool ikut = true, aktif = false;
  bool satelit = false, tampilKecepatan = true, tampilStatus = true;
  String animasi = '';
  String foto = '';
  String namaAku = '';
  StreamSubscription<DatabaseEvent>? _langgananPasangan;
  LatLng? _posisiPasangan;
  BitmapDescriptor? _ikonPasangan;
  String _roomIdKita = '';
  DateTime _terakhirKirimKita = DateTime.fromMillisecondsSinceEpoch(0);
  Offset? letak; // posisi penanda di layar, dari peta langsung
  bool bergeser = false;
  BitmapDescriptor? ikonAku;

  static const kunci = ['', '❄', '🫧', '🌸', '🤍'];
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
    _langgananPasangan?.cancel();
    gerak.dispose();
    denyut.dispose();
    panel.dispose();
    kamera.dispose();
    super.dispose();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final profil = _bacaMap(p.getString('profil'));
    final lat = p.getDouble('lat'), lng = p.getDouble('lng');
    setState(() {
      prefs = p;
      namaAku = (profil['a_nama'] ?? '').toString();
      final fotoBaru = (profil['a_foto'] ?? '').toString();
      if (fotoBaru != foto) {
        foto = fotoBaru;
        buatIkon();
      }
      if (lat != null && lng != null) {
        posisi = LatLng(lat, lng);
        if (map == null) {
          kamera.value = CameraPosition(target: posisi!, zoom: 17);
        }
      }
      satelit = p.getBool('satelit') ?? false;
      tampilKecepatan = p.getBool('tampilKecepatan') ?? true;
      tampilStatus = p.getBool('tampilStatus') ?? true;
      animasi = p.getString('animasi') ?? '';
      aktif = p.getBool('bagiLokasi') ?? false;
    });
    _roomIdKita = idRuangBerdua(
      (profil['a_nama'] ?? '').toString(),
      (profil['p_nama'] ?? '').toString(),
    );
    _langgananPasangan?.cancel();
    _langgananPasangan =
        dengarPosisiPasangan(_roomIdKita, (lat, lng, nama, ts) {
      if (!mounted) return;
      setState(() => _posisiPasangan = LatLng(lat, lng));
      _buatIkonPasangan(nama);
    });
    if (animasi.isNotEmpty) gerak.repeat();
    if (ikonAku == null) buatIkon();
    if (!(p.getBool('izinAwal') ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => izinAwal());
    } else if (aktif) {
      mulai();
    }
  }

  Future<void> izinAwal() async {
    if (!mounted) return;
    final lanjut = await mintaIzinAwal(context);
    await prefs?.setBool('izinAwal', true);
    if (!lanjut || !mounted) return;
    final izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.always ||
        izin == LocationPermission.whileInUse) {
      await mulai();
    }
  }

  /// Gambar foto profil sebagai marker asli peta, supaya posisinya pas
  /// dan ikut bergerak saat peta digeser (tidak dihitung manual).
  Future<void> buatIkon() async {
    try {
      final dpr = View.of(context).devicePixelRatio;
      const ukuran = 56.0;
      final sisi = (ukuran * dpr).round();
      final rekam = ui.PictureRecorder();
      final canvas = Canvas(rekam);
      canvas.scale(dpr);
      const pusat = Offset(ukuran / 2, ukuran / 2);
      final dalam = Rect.fromCircle(center: pusat, radius: ukuran / 2 - 3);
      canvas.drawCircle(pusat, ukuran / 2, Paint()..color = Colors.white);
      canvas.drawOval(dalam, Paint()..color = const Color(0xFFF1E6D2));

      ui.Image? gambar;
      if (foto.isNotEmpty && File(foto).existsSync()) {
        try {
          final codec = await ui.instantiateImageCodec(
              await File(foto).readAsBytes(),
              targetWidth: sisi * 2);
          gambar = (await codec.getNextFrame()).image;
        } catch (_) {}
      }
      if (gambar != null) {
        canvas.clipPath(Path()..addOval(dalam));
        paintImage(canvas: canvas, rect: dalam, image: gambar, fit: BoxFit.cover);
      } else {
        canvas.drawCircle(pusat, 10, Paint()..color = ungu);
      }

      final gambarJadi = await rekam.endRecording().toImage(sisi, sisi);
      final bytes =
          await gambarJadi.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted || bytes == null) return;
      setState(() => ikonAku = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(),
          width: ukuran,
          height: ukuran));
    } catch (_) {}
  }

  /// Minta posisi layar langsung ke peta, dipakai untuk animasi penanda
  /// saat peta sedang diam.
  Future<void> letakkan() async {
    final m = map, p = posisi;
    if (m == null || p == null || !mounted) return;
    final skala =
        Platform.isAndroid ? MediaQuery.of(context).devicePixelRatio : 1.0;
    try {
      final s = await m.getScreenCoordinate(p);
      if (!mounted) return;
      setState(() => letak = Offset(s.x / skala, s.y / skala));
    } catch (_) {}
  }

  /// Ikon penanda pasangan: lingkaran rose berisi huruf pertama namanya.
  Future<void> _buatIkonPasangan(String nama) async {
    if (_ikonPasangan != null) return;
    try {
      final dpr = View.of(context).devicePixelRatio;
      const ukuran = 56.0;
      final sisi = (ukuran * dpr).round();
      final rekam = ui.PictureRecorder();
      final canvas = Canvas(rekam);
      canvas.scale(dpr);
      const pusat = Offset(ukuran / 2, ukuran / 2);
      canvas.drawCircle(pusat, ukuran / 2, Paint()..color = Colors.white);
      canvas.drawCircle(pusat, ukuran / 2 - 3,
          Paint()..color = const Color(0xFFC1664B));
      final huruf =
          nama.trim().isEmpty ? 'P' : nama.trim()[0].toUpperCase();
      final tp = TextPainter(
        text: TextSpan(
          text: huruf,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pusat - Offset(tp.width / 2, tp.height / 2));
      final gambarJadi = await rekam.endRecording().toImage(sisi, sisi);
      final bytes =
          await gambarJadi.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted || bytes == null) return;
      setState(() => _ikonPasangan = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(),
          width: ukuran,
          height: ukuran));
    } catch (_) {}
  }

  void pesan(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> mulai() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!mounted) return;
        pesan('Nyalakan GPS dulu, lalu tekan tombol posisi lagi');
        await Geolocator.openLocationSettings();
        return;
      }
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        return;
      }
      if (izin == LocationPermission.denied || !mounted) return;
      setState(() => aktif = true);
      await prefs?.setBool('bagiLokasi', true);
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
        if (prefs?.getBool('bagiLokasi') == false) {
          matikan();
          return;
        }
        final titik = LatLng(p.latitude, p.longitude);
        final pertama = posisi == null;
        setState(() {
          posisi = titik;
          kmj = p.speed * 3.6 < 2 ? 0.0 : p.speed * 3.6;
        });
        letakkan();
        prefs?.setDouble('lat', p.latitude);
        prefs?.setDouble('lng', p.longitude);
        final kiniKita = DateTime.now();
        if (kiniKita.difference(_terakhirKirimKita).inSeconds >= 8) {
          _terakhirKirimKita = kiniKita;
          kirimPosisiIkatan(_roomIdKita, p.latitude, p.longitude, namaAku);
        }
        if (ikut) {
          map?.animateCamera(CameraUpdate.newLatLngZoom(
              titik, pertama ? 17 : kamera.value.zoom));
        }
      }, onError: (_) {
        if (mounted) pesan('Lokasi belum terbaca, cek GPS');
      });
    } catch (_) {
      if (mounted) pesan('Lokasi belum bisa dimulai, cek GPS');
    }
  }

  void matikan() {
    aliran?.cancel();
    aliran = null;
    hapusPosisiIkatan(_roomIdKita);
    prefs?.setBool('bagiLokasi', false);
    setState(() {
      aktif = false;
      kmj = 0;
    });
  }

  void keSaya() {
    ikut = true;
    if (posisi != null) {
      map?.animateCamera(CameraUpdate.newLatLngZoom(posisi!, 17));
    }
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

  void lapisan() {
    panelLapisan(
      context,
      satelit: satelit,
      onSatelit: (v) {
        setState(() => satelit = v);
        prefs?.setBool('satelit', v);
      },
      kecepatan: tampilKecepatan,
      onKecepatan: (v) {
        setState(() => tampilKecepatan = v);
        prefs?.setBool('tampilKecepatan', v);
      },
      status: tampilStatus,
      onStatus: (v) {
        setState(() => tampilStatus = v);
        prefs?.setBool('tampilStatus', v);
      },
      animasi: math.max(0, kunci.indexOf(animasi)),
      onAnimasi: (i) {
        setState(() => animasi = kunci[i]);
        prefs?.setString('animasi', kunci[i]);
        if (i == 0) {
          gerak.stop();
        } else {
          gerak.repeat();
        }
      },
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
          child: SizedBox(
              width: 50,
              height: 50,
              child: Center(child: IkonPeta(bentuk))),
        ),
      );

  Widget label(String t, [Widget? ikon]) => Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (ikon != null) ...[
            ikon,
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(t,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700)),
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
                      shadows: const [
                        Shadow(color: Colors.white, blurRadius: 6)
                      ]),
                ),
              );
            }),
        ]),
      );

  Widget gelembung() => Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFF1E6D2),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(color: Colors.black38, blurRadius: 6)
          ],
        ),
        child: ClipOval(
          child: foto.isNotEmpty && File(foto).existsSync()
              ? Image.file(File(foto), fit: BoxFit.cover)
              : const Icon(Icons.person_rounded, size: 32),
        ),
      );

  Widget penanda() =>
      Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (tampilStatus && widget.mood != 'Mood kamu?') label(widget.mood),
        if (tampilKecepatan && aktif)
          label(kmj.round() == 0 ? 'tinggal' : '${kmj.round()} km/h',
              ikonKecepatan(18)),
        const SizedBox(height: 2),
        AnimatedBuilder(
          animation: denyut,
          child: gelembung(),
          builder: (_, anak) => Transform.scale(
              scale: 1 + math.sin(denyut.value * math.pi * 2) * .06,
              child: anak),
        ),
      ]);

  Widget cincin() => AnimatedBuilder(
        animation: denyut,
        builder: (_, __) {
          final t = denyut.value;
          return Center(
            child: Container(
              width: 56 + t * 70,
              height: 56 + t * 70,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ungu.withAlpha(((1 - t) * 100).round())),
            ),
          );
        },
      );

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
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 8)
              ],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Bersama selama',
                  style: TextStyle(fontSize: 14, height: 1.2)),
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: '$hari',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900)),
                const TextSpan(text: ' hari', style: TextStyle(fontSize: 14)),
              ])),
            ]),
          ),
        ),
      );

  Widget kotak(Widget ikon, String teks, Color warna, VoidCallback aksi) =>
      Expanded(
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
                  Text(teks,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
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
    if (prefs == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return LayoutBuilder(builder: (_, ukuran) {
      final kecil = 28 / ukuran.maxHeight;
      final jarakBawah = ukuran.maxHeight * 0.3;
      return Stack(children: [
        const Positioned.fill(child: LatarHangat()),
        Listener(
          onPointerMove: (e) {
            if (e.delta.distance > 1) ikut = false;
          },
          child: GoogleMap(
            initialCameraPosition: kamera.value,
            mapType: satelit ? MapType.hybrid : MapType.normal,
            style: _gayaPeta,
            padding: EdgeInsets.only(bottom: jarakBawah),
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            myLocationButtonEnabled: false,
            compassEnabled: false,
            onMapCreated: (c) {
              map = c;
              letakkan();
            },
            onCameraMoveStarted: () => setState(() => bergeser = true),
            onCameraMove: (k) => kamera.value = k,
            onCameraIdle: () async {
              await letakkan();
              if (mounted) setState(() => bergeser = false);
            },
            circles: {
              if (posisi != null)
                Circle(
                  circleId: const CircleId('aku'),
                  center: posisi!,
                  radius: 60,
                  fillColor: const Color(0x448B6CF6),
                  strokeColor: Colors.white,
                  strokeWidth: 2,
                ),
            },
            markers: {
              if (posisi != null && ikonAku != null)
                Marker(
                  markerId: const MarkerId('aku'),
                  position: posisi!,
                  icon: ikonAku!,
                  anchor: const Offset(0.5, 0.5),
                  consumeTapEvents: true,
                ),
              if (_posisiPasangan != null && _ikonPasangan != null)
                Marker(
                  markerId: const MarkerId('pasangan'),
                  position: _posisiPasangan!,
                  icon: _ikonPasangan!,
                  anchor: const Offset(0.5, 0.5),
                  infoWindow: const InfoWindow(title: 'Pasangan'),
                ),
            },
          ),
        ),
        // Animasi (denyut, jejak) hanya tampil saat peta diam dan posisi
        // layarnya sudah pasti. Saat digeser, marker asli di peta yang
        // terlihat, supaya tidak ada selisih/geser.
        if (posisi != null && letak != null && !bergeser)
          Positioned(
            left: letak!.dx - 100,
            top: letak!.dy - 110,
            width: 200,
            height: 220,
            child: IgnorePointer(
              child: Stack(children: [
                Positioned.fill(child: cincin()),
                if (gaya.containsKey(animasi)) Positioned.fill(child: jejak()),
                Positioned(
                    left: 30, top: 0, width: 140, height: 138, child: penanda()),
              ]),
            ),
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bulat(Bentuk.setelan, setelan),
                    Expanded(
                        child: Align(heightFactor: 1, child: kartuHari())),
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
                    bottom: bawah + 36,
                    child: GestureDetector(
                        onTap: widget.onMain, child: const IkonPet()),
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
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: ListView(
                controller: gulung,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                          color: Colors.black12,
                          borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    kotak(const IkonLokasi(), 'Lokasi',
                        const Color(0xFFD9F2FF), widget.onLokasi),
                    kotak(const IkonMomen(), 'Momen',
                        const Color(0xFFE7E9FF), widget.onMomen),
                    kotak(const IkonMain(), 'Main', const Color(0xFFFFDDF0),
                        widget.onMain),
                  ]),
                  const SizedBox(height: 8),
                  baris(Icons.volunteer_activism_outlined,
                      'Kangen ${widget.missu}', widget.onKangen),
                  baris(Icons.add_reaction_outlined, widget.mood,
                      widget.onMomen),
                  baris(Icons.event_outlined, widget.terdekat,
                      widget.onPenting),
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
