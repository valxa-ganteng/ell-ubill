import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'lapisan.dart';
import 'tempat.dart';

const _abu = Color(0xFFF1E6D2);
const _hitam = Color(0xFF40302A);
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

const _gayaPeta = '''
[
  {"featureType": "landscape", "elementType": "geometry", "stylers": [{"color":"#f4f5f7"}]},
  {"featureType": "landscape.man_made", "elementType": "geometry.stroke", "stylers": [{"color":"#d5dbe3"}]},
  {"featureType": "road", "elementType": "geometry", "stylers": [{"color":"#c6d1de"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color":"#5b6b80"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color":"#9fdcf0"}]}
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

// ------------------------------------------------------------- Sinkron peta
// Posisi berdua dibagi lewat Realtime Database di
// locations/{roomId}/{uid} supaya peta di Tab Kita dan halaman Lokasi
// sama-sama menampilkan titik pasangan secara live. roomId sama dengan
// ruang nobar (dari nama berdua di Tab Profil).

/// ID ruang bersama dari nama berdua.
String idRuangBerdua(String a, String b) {
  String bersih(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final aa = bersih(a);
  final bb = bersih(b);
  return '${aa.isEmpty ? 'ell' : aa}-${bb.isEmpty ? 'ubill' : bb}-berdua';
}

String uidFirebaseLokal() {
  try {
    if (Firebase.apps.isEmpty) return '';
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  } catch (_) {
    return '';
  }
}

/// Kirim posisi sendiri ke database bersama (pemanggil membatasi throttle).
Future<void> kirimPosisiIkatan(
    String roomId, double lat, double lng, String nama) async {
  try {
    if (Firebase.apps.isEmpty) return;
    final uid = uidFirebaseLokal();
    if (uid.isEmpty || roomId.isEmpty) return;
    await FirebaseDatabase.instance.ref('locations/$roomId/$uid').set({
      'lat': lat,
      'lng': lng,
      'nama': nama,
      'ts': ServerValue.timestamp,
    });
  } catch (_) {}
}

/// Hapus posisi sendiri (dipakai saat membagikan lokasi dimatikan).
Future<void> hapusPosisiIkatan(String roomId) async {
  try {
    if (Firebase.apps.isEmpty) return;
    final uid = uidFirebaseLokal();
    if (uid.isEmpty || roomId.isEmpty) return;
    await FirebaseDatabase.instance.ref('locations/$roomId/$uid').remove();
  } catch (_) {}
}

/// Dengar posisi pasangan di ruang yang sama. Null bila Firebase belum siap.
StreamSubscription<DatabaseEvent>? dengarPosisiPasangan(
  String roomId,
  void Function(double lat, double lng, String nama, int ts) onPasangan,
) {
  try {
    if (Firebase.apps.isEmpty || roomId.isEmpty) return null;
    final uidKu = uidFirebaseLokal();
    return FirebaseDatabase.instance
        .ref('locations/$roomId')
        .onValue
        .listen((ev) {
      final v = ev.snapshot.value;
      if (v is! Map) return;
      v.forEach((k, val) {
        if (k.toString() == uidKu || val is! Map) return;
        final lat = (val['lat'] as num?)?.toDouble();
        final lng = (val['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) return;
        onPasangan(
          lat,
          lng,
          (val['nama'] ?? '').toString(),
          (val['ts'] as num?)?.toInt() ?? 0,
        );
      });
    }, onError: (_) {});
  } catch (_) {
    return null;
  }
}

class LokasiPage extends StatefulWidget {
  const LokasiPage({super.key});

  @override
  State<LokasiPage> createState() => _LokasiState();
}

class _LokasiState extends State<LokasiPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Map<String, dynamic> data = {};
  Map<String, dynamic> profil = {};
  SharedPreferences? prefs;
  GoogleMapController? map;
  final kamera = ValueNotifier<CameraPosition>(
      const CameraPosition(target: LatLng(-6.9175, 107.6191), zoom: 12));
  final tinggi = ValueNotifier<double>(0.45);
  late final AnimationController denyut = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  bool ikut = true;
  bool satelit = false;
  bool tampilKecepatan = true;
  bool tampilStatus = true;
  bool bagi = false;
  Position? pos;
  LatLng? titikAlamat;
  String alamat = 'Mencari alamat...';
  String cuaca = 'Lihat cuaca';
  int kodeCuaca = 0;
  int? baterai;
  bool mengisi = false;
  bool online = true;
  String sinyal = '--';
  DateTime? diperbarui;
  DateTime hari = DateTime.now();
  int hitung = 0;
  Offset? letak; // posisi penanda di layar, dihitung oleh peta
  bool bergeser = false;
  BitmapDescriptor? ikonAku;
  String? masalah; // GPS mati, izin mati, atau lokasi dimatikan
  StreamSubscription<ServiceStatus>? aliranGps;

  StreamSubscription<Position>? aliran;
  StreamSubscription<DatabaseEvent>? _langgananPasangan;
  LatLng? _posisiPasangan;
  String _namaPasanganLokasi = '';
  String _roomIdLokasi = '';
  DateTime _terakhirKirimPosisi = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<BatteryState>? aliranBaterai;
  StreamSubscription<List<ConnectivityResult>>? aliranSinyal;
  Timer? detak;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    muat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    aliran?.cancel();
    _langgananPasangan?.cancel();
    aliranBaterai?.cancel();
    aliranSinyal?.cancel();
    aliranGps?.cancel();
    detak?.cancel();
    denyut.dispose();
    kamera.dispose();
    tinggi.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && prefs != null) {
      cekHp();
      mulai();
    }
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final lat = p.getDouble('lat'), lng = p.getDouble('lng');
    // Semua parsing dilakukan sebelum setState supaya data rusak tidak
    // menghentikan setState di tengah jalan.
    final dataBaru = _bacaMap(p.getString('lokasi'));
    final profilBaru = _bacaMap(p.getString('profil'));

    setState(() {
      prefs = p;
      data = dataBaru;
      profil = profilBaru;
      satelit = p.getBool('satelit') ?? false;
      tampilKecepatan = p.getBool('tampilKecepatan') ?? true;
      tampilStatus = p.getBool('tampilStatus') ?? true;
      bagi = p.getBool('bagiLokasi') ?? false;
      if (lat != null && lng != null) {
        kamera.value = CameraPosition(target: LatLng(lat, lng), zoom: 16.5);
      }
    });
    _roomIdLokasi = idRuangBerdua(
      (profil['a_nama'] ?? '').toString(),
      (profil['p_nama'] ?? '').toString(),
    );
    _langgananPasangan?.cancel();
    _langgananPasangan =
        dengarPosisiPasangan(_roomIdLokasi, (lat, lng, nama, ts) {
      if (!mounted) return;
      setState(() {
        _posisiPasangan = LatLng(lat, lng);
        _namaPasanganLokasi = nama;
      });
    });
    aliranBaterai =
        Battery().onBatteryStateChanged.listen((_) => cekHp(), onError: (_) {});
    aliranSinyal = Connectivity()
        .onConnectivityChanged
        .listen((_) => cekHp(), onError: (_) {});
    aliranGps = Geolocator.getServiceStatusStream()
        .listen((_) => cekHp(), onError: (_) {});
    detak = Timer.periodic(const Duration(seconds: 5), (_) {
      hitung++;
      if (hitung % 6 == 0 && pos != null) catat(pos!);
      cekHp();
    });
    cekHp();
    mulai();
    buatIkon();
  }

  /// Gambar foto profil sebagai marker asli peta, supaya ikut bergerak
  /// saat peta digeser.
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
      canvas.drawOval(dalam, Paint()..color = const Color(0xFFEDE7FF));

      ui.Image? foto;
      final f = (profil['a_foto'] ?? '').toString();
      if (f.isNotEmpty && File(f).existsSync()) {
        try {
          final codec = await ui.instantiateImageCodec(
              await File(f).readAsBytes(),
              targetWidth: sisi * 2);
          foto = (await codec.getNextFrame()).image;
        } catch (_) {}
      }
      if (foto != null) {
        canvas.clipPath(Path()..addOval(dalam));
        paintImage(canvas: canvas, rect: dalam, image: foto, fit: BoxFit.cover);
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

  /// Minta posisi layar langsung ke peta untuk animasi penanda.
  Future<void> letakkan() async {
    final m = map, p = pos;
    if (m == null || p == null || !mounted) return;
    // Android mengembalikan piksel fisik, iOS sudah piksel logis.
    final skala =
        Platform.isAndroid ? MediaQuery.of(context).devicePixelRatio : 1.0;
    try {
      final s =
          await m.getScreenCoordinate(LatLng(p.latitude, p.longitude));
      if (!mounted) return;
      setState(() => letak = Offset(s.x / skala, s.y / skala));
    } catch (_) {}
  }

  Future<void> cekLokasi() async {
    try {
      final layanan = await Geolocator.isLocationServiceEnabled();
      final izin = await Geolocator.checkPermission();
      if (!mounted) return;
      final baru = !(prefs?.getBool('bagiLokasi') ?? false)
          ? 'Lokasi off'
          : !layanan
              ? 'GPS mati'
              : izin == LocationPermission.denied ||
                      izin == LocationPermission.deniedForever
                  ? 'Izin mati'
                  : null;
      if (baru == masalah) return;
      final sebelumnya = masalah;
      setState(() => masalah = baru);
      // mulai() sendiri yang menghentikan aliran dan mengisi teks alamat.
      if (baru != null || sebelumnya != null) await mulai();
    } catch (_) {}
  }

  /// Nama WiFi, atau nama operator untuk data seluler. Null jika tidak bisa
  /// dibaca, sehingga tampilan kembali ke 'WiFi' atau 'Cell'.
  Future<String?> namaJaringan(bool wifi) async {
    try {
      final mentah = wifi
          ? await NetworkInfo().getWifiName()
          : await const MethodChannel('ellubill/operator')
              .invokeMethod<String>('nama');
      final n = (mentah ?? '').replaceAll('"', '').trim();
      if (n.isEmpty || n == '<unknown ssid>') return null;
      // Dipotong supaya baris status tidak melebar melewati layar.
      return n.length > 12 ? '${n.substring(0, 11)}…' : n;
    } catch (_) {
      return null;
    }
  }

  Future<void> cekHp() async {
    cekLokasi();
    try {
      final b = await Battery().batteryLevel;
      final keadaan = await Battery().batteryState;
      final s = await Connectivity().checkConnectivity();
      var ada = false;
      try {
        final r = await InternetAddress.lookup('google.com')
            .timeout(const Duration(seconds: 3));
        ada = r.isNotEmpty;
      } catch (_) {}
      final pakaiWifi = s.contains(ConnectivityResult.wifi);
      final jaringan = ada ? await namaJaringan(pakaiWifi) : null;
      if (!mounted) return;
      final baruOnline = ada && !online;
      setState(() {
        baterai = b;
        mengisi = keadaan == BatteryState.charging ||
            keadaan == BatteryState.full;
        online = ada;
        sinyal = !ada
            ? 'Offline'
            : jaringan ?? (pakaiWifi ? 'WiFi' : 'Cell');
      });
      if (baruOnline && pos != null) {
        final t = LatLng(pos!.latitude, pos!.longitude);
        cariAlamat(t);
        cariCuaca(t);
      }
    } catch (_) {}
  }

  void berhenti(String teks) {
    aliran?.cancel();
    aliran = null;
    if (!mounted) return;
    setState(() {
      pos = null;
      titikAlamat = null;
      alamat = teks;
    });
  }

  Future<void> mulai() async {
    bagi = prefs?.getBool('bagiLokasi') ?? false;
    if (!bagi) {
      berhenti('Lokasi belum dinyalakan. Tekan di sini.');
      return;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        berhenti('GPS mati. Tekan di sini.');
        return;
      }
      final izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        berhenti('Izin lokasi belum diberikan. Tekan di sini.');
        return;
      }
      if (!mounted) return;
      await aliran?.cancel();
      if (!mounted) return;
      aliran = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: 5),
      ).listen(terima, onError: (_) {});
      terima(await Geolocator.getCurrentPosition());
    } catch (_) {}
  }

  void terima(Position p) {
    if (!mounted || !bagi) return;
    final pertama = pos == null;
    setState(() => pos = p);
    letakkan();
    final t = LatLng(p.latitude, p.longitude);
    prefs?.setDouble('lat', p.latitude);
    prefs?.setDouble('lng', p.longitude);
    final kiniPos = DateTime.now();
    if (kiniPos.difference(_terakhirKirimPosisi).inSeconds >= 8) {
      _terakhirKirimPosisi = kiniPos;
      kirimPosisiIkatan(
        _roomIdLokasi,
        p.latitude,
        p.longitude,
        (profil['a_nama'] ?? '').toString(),
      );
    }
    if (ikut) {
      map?.animateCamera(CameraUpdate.newLatLngZoom(
          t, pertama ? 16.5 : kamera.value.zoom));
    }
    if (titikAlamat == null || jarak(titikAlamat!, t) > 30) {
      titikAlamat = t;
      cariAlamat(t);
      cariCuaca(t);
      catat(p);
    }
  }

  void keSaya() {
    ikut = true;
    if (pos != null) {
      map?.animateCamera(CameraUpdate.newLatLngZoom(
          LatLng(pos!.latitude, pos!.longitude), 16.5));
    } else {
      mulai();
    }
  }

  void segarkan() {
    titikAlamat = null;
    cekHp();
    mulai();
  }

  double jarak(LatLng a, LatLng b) => Geolocator.distanceBetween(
      a.latitude, a.longitude, b.latitude, b.longitude);

  Future<dynamic> ambil(String url) async {
    final h = HttpClient();
    try {
      final r = await h.getUrl(Uri.parse(url));
      r.headers.set('User-Agent', 'EllUbill/1.0 (aplikasi pribadi)');
      final j = await r.close();
      return jsonDecode(await j.transform(utf8.decoder).join());
    } finally {
      h.close();
    }
  }

  Future<void> cariAlamat(LatLng t) async {
    try {
      final j = await ambil(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${t.latitude}&lon=${t.longitude}&accept-language=id');
      if (!mounted || !bagi) return;
      setState(() =>
          alamat = (j['display_name'] ?? 'Alamat tidak ditemukan').toString());
      final r = riwayat;
      if (r.isNotEmpty) {
        r.last['a'] = alamat;
        data['riwayat'] = r;
        simpan();
      }
    } catch (_) {
      if (mounted) setState(() => alamat = 'Alamat belum bisa dimuat');
    }
  }

  Future<void> cariCuaca(LatLng t) async {
    try {
      final j = await ambil(
          'https://api.open-meteo.com/v1/forecast?latitude=${t.latitude}&longitude=${t.longitude}&current=temperature_2m,weather_code');
      final suhu = (j['current']['temperature_2m'] as num).round();
      final k = (j['current']['weather_code'] as num).toInt();
      final teks = k == 0
          ? 'Cerah'
          : k <= 3
              ? 'Berawan'
              : k <= 48
                  ? 'Berkabut'
                  : k >= 95
                      ? 'Badai'
                      : 'Hujan';
      if (mounted) {
        setState(() {
          kodeCuaca = k;
          cuaca = '$teks $suhu°';
        });
      }
    } catch (_) {}
  }

  Icon _ikonCuaca() {
    if (kodeCuaca == 0) {
      return const Icon(Icons.wb_sunny_rounded, size: 14, color: Color(0xFFF59E0B));
    }
    if (kodeCuaca <= 3) {
      return const Icon(Icons.wb_cloudy_rounded, size: 14, color: Color(0xFF4FB3F6));
    }
    if (kodeCuaca <= 48) {
      return const Icon(Icons.cloud_rounded, size: 14, color: Color(0xFF94A3B8));
    }
    if (kodeCuaca >= 95) {
      return const Icon(Icons.thunderstorm_rounded, size: 14, color: Color(0xFF7C3AED));
    }
    return const Icon(Icons.grain_rounded, size: 14, color: Color(0xFF3B82F6));
  }

  // Hanya entri Map yang diambil. whereType menjaga identitas Map,
  // jadi perubahan pada r.last tetap tersimpan lewat data['riwayat'].
  List<Map<String, dynamic>> get riwayat {
    final v = data['riwayat'];
    if (v is! List) return [];
    return List<Map<String, dynamic>>.from(v.whereType<Map<String, dynamic>>());
  }

  void catat(Position p) {
    if (!bagi || !mounted) return;
    final kini = DateTime.now();
    final r = riwayat;
    final t = LatLng(p.latitude, p.longitude);
    final lanjut = r.isNotEmpty &&
        kini.difference(DateTime.fromMillisecondsSinceEpoch(r.last['s'] as int)).inMinutes < 3 &&
        jarak(
              LatLng((r.last['lat'] as num).toDouble(), (r.last['lng'] as num).toDouble()),
              t,
            ) <
            100;
    if (lanjut) {
      r.last['s'] = kini.millisecondsSinceEpoch;
    } else {
      r.add({
        'lat': p.latitude,
        'lng': p.longitude,
        'a': alamat,
        'm': kini.millisecondsSinceEpoch,
        's': kini.millisecondsSinceEpoch,
      });
      if (r.length > 200) r.removeAt(0);
    }
    setState(() {
      data['riwayat'] = r;
      diperbarui = kini;
    });
    simpan();
  }

  void simpan() {
    prefs?.setString('lokasi', jsonEncode(data));
  }

  String get nama {
    final n = (profil['p_nama'] ?? '').toString();
    return n.isEmpty ? 'Pasangan' : n;
  }

  String get namaku {
    final n = (profil['a_nama'] ?? '').toString();
    return n.isEmpty ? 'Aku' : n;
  }

  List<Map<String, dynamic>> get tempat {
    final v = data['tempat'];
    if (v is! List) return [];
    return List<Map<String, dynamic>>.from(v.whereType<Map<String, dynamic>>());
  }

  Map<String, dynamic>? get diTempat {
    if (pos == null) return null;
    final t = LatLng(pos!.latitude, pos!.longitude);
    for (final x in tempat) {
      final lat = x['lat'];
      final lng = x['lng'];
      if (lat is! num || lng is! num) continue;
      final radius = x['r'];
      final batas = radius is num ? radius.toDouble() : 100.0;
      if (jarak(LatLng(lat.toDouble(), lng.toDouble()), t) <= batas) {
        return x;
      }
    }
    return null;
  }

  String lama(int menit) => menit < 60
      ? '${menit}min'
      : menit < 1440
          ? '${menit ~/ 60}j'
          : '${menit ~/ 1440}d';

  String get tinggal {
    final r = riwayat;
    if (pos == null || r.isEmpty) return 'Mencari...';
    final s = (r.last['s'] as num).toInt();
    final m = (r.last['m'] as num).toInt();
    return 'Tinggal ${lama((s - m) ~/ 60000)}';
  }

  double angka(String k, double awal) {
    final v = data[k];
    return v is num ? v.toDouble() : awal;
  }

  void pesan(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  void segera() => pesan('Segera hadir');

  Future<void> buka(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> bukaPeta(num lat, num lng) =>
      buka('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

  Future<void> bukaIzin() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const IzinPage()));
    if (mounted) await mulai();
  }

  void tekanAlamat() {
    if (pos == null) {
      bukaIzin();
    } else {
      bukaPeta(pos!.latitude, pos!.longitude);
    }
  }

  Future<void> tampilanJalan() async {
    if (pos == null) return pesan('Lokasi belum ketemu');
    await buka(
        'https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=${pos!.latitude},${pos!.longitude}');
  }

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
    );
  }

  // ============== HALAMAN PENGATURAN ==============
  Future<void> halaman(
      String judul, List<Widget> Function(StateSetter) isi) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(
          builder: (c, set) => Scaffold(
            appBar: AppBar(title: Text(judul), centerTitle: true),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: isi(set),
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget saklar(String k, String judul, String isi, StateSetter set) => Card(
        elevation: 0,
        color: _abu,
        child: SwitchListTile(
          activeColor: ungu,
          title: Text(judul),
          subtitle: Text(isi),
          value: data[k] == true,
          onChanged: (v) {
            set(() => data[k] = v);
            simpan();
          },
        ),
      );

  Widget menu(String ikon, String judul, String isi, VoidCallback aksi) => Card(
        elevation: 0,
        color: _abu,
        child: ListTile(
          leading: Text(ikon, style: const TextStyle(fontSize: 26)),
          title: Text(judul,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          subtitle: Text(isi),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: aksi,
        ),
      );

  Widget besar(String nilai, String satuan) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text(nilai,
            style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
        Text(satuan, style: const TextStyle(fontSize: 16)),
      ]);

  void kecepatan() => halaman('Peringatan kecepatan', (set) {
        final v = angka('cepat', 100);
        return [
          Text('Beri tahu saya saat $nama melebihi kecepatan',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 240,
              height: 240,
              child: CustomPaint(
                painter: _Busur((v - 20) / 180),
                child: Center(child: besar('${v.round()}', 'km/h')),
              ),
            ),
          ),
          Slider(
            activeColor: ungu,
            min: 20,
            max: 200,
            divisions: 18,
            value: v,
            onChanged: (x) {
              set(() => data['cepat'] = x);
              simpan();
            },
          ),
          saklar('cepaton', 'Notifikasi Push', 'Aktif setelah tersambung', set),
        ];
      });

  void terdekat() => halaman('Terdekat Peringatan', (set) {
        final v = angka('dekat', 300);
        return [
          Text(
              'Beri tahu saya saat $nama berada dalam ${v.round()} meter darimu',
              textAlign: TextAlign.center),
          const SizedBox(height: 32),
          besar('${v.round()}', 'meter'),
          Slider(
            activeColor: ungu,
            min: 300,
            max: 1000,
            divisions: 14,
            value: v,
            onChanged: (x) {
              set(() => data['dekat'] = x);
              simpan();
            },
          ),
          const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text('300'), Text('1000')]),
          const SizedBox(height: 16),
          saklar('dekaton', 'Notifikasi Push', 'Aktif setelah tersambung', set),
        ];
      });

  String jam(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Widget waktu(String k, int awal, IconData ikon, String judul,
      StateSetter set) {
    final m = angka(k, awal.toDouble()).toInt();
    return Expanded(
      child: InkWell(
        onTap: () async {
          final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
          if (t != null) {
            set(() => data[k] = t.hour * 60 + t.minute);
            simpan();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Icon(ikon, color: ungu),
            Text(judul),
            Text(jam(m),
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }

  void tidur() => halaman('Laporan tidur', (set) {
        final a = angka('tidur', 1380).toInt();
        final b = angka('bangun', 420).toInt();
        final d = (b - a + 1440) % 1440;
        return [
          const Center(child: Text('😴', style: TextStyle(fontSize: 64))),
          const SizedBox(height: 24),
          const Text('Tujuan tidur saya', style: TextStyle(fontSize: 18)),
          Card(
            elevation: 0,
            color: _abu,
            child: Row(children: [
              waktu('tidur', 1380, Icons.bed_outlined, 'Waktu tidur', set),
              waktu('bangun', 420, Icons.wb_sunny_outlined, 'Waktu bangun',
                  set),
            ]),
          ),
          Text('Durasi: ${d ~/ 60} jam ${d % 60} menit'),
          const SizedBox(height: 24),
          const Text('Target tidur pasangan', style: TextStyle(fontSize: 18)),
          menu('🌙', 'Waktu tidur', 'Segera hadir', segera),
          menu('☀️', 'Waktu bangun', 'Segera hadir', segera),
          const SizedBox(height: 24),
          const Text('Beri Tahu Saya', style: TextStyle(fontSize: 18)),
          saklar('ingatTidur', 'Waktunya tidur', 'Ingatkan aku', set),
          saklar('laporTidur', 'Laporan tidur',
              'Saat laporan tidur pasanganmu siap', set),
        ];
      });

  Future<void> bukaTempat(StateSetter set, [int? i]) async {
    final titik = pos != null
        ? LatLng(pos!.latitude, pos!.longitude)
        : kamera.value.target;
    final hasil = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => TambahTempatPage(
          lama: i == null ? null : tempat[i],
          posisi: titik,
          alamat: pos != null ? alamat : '',
          pasangan: nama,
        ),
      ),
    );
    if (hasil == null || !mounted) return;
    final list = tempat;
    if (hasil['hapus'] == true) {
      if (i != null) list.removeAt(i);
    } else if (i == null) {
      list.add(hasil);
    } else {
      list[i] = hasil;
    }
    set(() => data['tempat'] = list);
    simpan();
  }

  void peringatanTempat() => halaman('Peringatan Lokasi', (set) {
        final list = tempat;
        return [
          const Text(
              'Tetapkan tempat favorit seperti Rumah, Kantor, atau Sekolah untuk mendapatkan notifikasi ketika lokasi pasangan Anda berubah.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
              onPressed: () => bukaTempat(set),
              icon: const Icon(Icons.add_rounded, color: ungu),
              label: const Text('Tambahkan tempat baru',
                  style: TextStyle(color: ungu))),
          for (var i = 0; i < list.length; i++)
            Card(
              elevation: 0,
              color: _abu,
              child: ListTile(
                leading: Text(emojiTempat(list[i]),
                    style: const TextStyle(fontSize: 26)),
                title: Text((list[i]['n'] ?? '').toString()),
                subtitle: const Text('Ditambahkan oleh saya'),
                trailing: IconButton(
                  style: IconButton.styleFrom(backgroundColor: ungu),
                  icon: Icon(
                      list[i]['on'] == true
                          ? Icons.notifications_rounded
                          : Icons.notifications_off_rounded,
                      color: Colors.white),
                  onPressed: () {
                    list[i]['on'] = list[i]['on'] != true;
                    set(() => data['tempat'] = list);
                    simpan();
                  },
                ),
                onTap: () => bukaTempat(set, i),
              ),
            ),
        ];
      });

  void kustom() => halaman(
      'Perlindungan Langsung',
      (set) => [
            menu('📍', 'Izin lokasi', 'GPS, izin aplikasi, bagikan lokasi',
                bukaIzin),
            menu('🚗', 'Peringatan kecepatan',
                'Batas ${angka('cepat', 100).round()} km/h', kecepatan),
            menu('🏠', 'Peringatan Lokasi', 'Tiba atau meninggalkan tempat',
                peringatanTempat),
            menu('📏', 'Peringatan Sekitar',
                'Jarak ${angka('dekat', 300).round()} meter', terdekat),
            menu('😴', 'Peringatan Tidur', 'Tidur, bangun, begadang', tidur),
            saklar('baton', 'Peringatan Baterai Lemah', 'Di bawah 20%', set),
          ]);

  // ============== BAGIAN TAMPILAN ==============
  Widget tombol(IconData ikon, VoidCallback aksi) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: Colors.black38,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: aksi,
          child: SizedBox(
              width: 46,
              height: 46,
              child: Icon(ikon, color: _hitam, size: 23)),
        ),
      );

  ImageProvider? get fotoku {
    final f = (profil['a_foto'] ?? '').toString();
    return f.isNotEmpty && File(f).existsSync() ? FileImage(File(f)) : null;
  }

  Widget avatar(double r) => CircleAvatar(
        radius: r,
        backgroundColor: const Color(0xFFEDE7FF),
        backgroundImage: fotoku,
        child: fotoku == null
            ? const Icon(Icons.face_rounded, color: ungu)
            : null,
      );

  Widget label(String t, Widget ikon) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ikon,
          const SizedBox(width: 6),
          Text(t,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget penanda() {
    final kmj = pos == null ? 0 : (pos!.speed * 3.6).round();
    return Stack(children: [
      Positioned.fill(
        child: AnimatedBuilder(
          animation: denyut,
          builder: (_, __) {
            final t = denyut.value;
            return Center(
              child: Container(
                width: 58 + t * 70,
                height: 58 + t * 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ungu.withAlpha(((1 - t) * 100).round()),
                ),
              ),
            );
          },
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 139,
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (tampilStatus)
            label(tinggal,
                const Icon(Icons.access_time_rounded, size: 16, color: ungu)),
          if (tampilKecepatan && kmj >= 2)
            label('$kmj km/h', ikonKecepatan(16)),
          AnimatedBuilder(
            animation: denyut,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 6)],
              ),
              child: avatar(26),
            ),
            builder: (_, anak) => Transform.scale(
              scale: 1 + math.sin(denyut.value * math.pi * 2) * .06,
              child: anak,
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget info(Widget ikon, String teks) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        ikon,
        const SizedBox(width: 6),
        Text(teks,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: _hitam)),
      ]);

  String get lalu {
    if (!online) return 'Offline';
    if (diperbarui == null) return 'Di dalam App';
    final m = DateTime.now().difference(diperbarui!).inMinutes;
    return m < 1 ? 'Di dalam App' : '$m min lalu';
  }

  Widget kotakKecil(Widget ikon, String judul, String isi, VoidCallback aksi,
          {bool pil = false}) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: aksi,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(children: [
                  SizedBox(height: 34, child: Center(child: ikon)),
                  const SizedBox(height: 6),
                  Text(judul,
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: pil ? 10 : 0, vertical: 2),
                    decoration: BoxDecoration(
                      color: pil ? _hitam : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(isi,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          color: pil ? Colors.white : Colors.black54,
                        )),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget emoji(String e) => Text(e, style: const TextStyle(fontSize: 26));

  Widget kotak(Color latar, String ikon, String judul, VoidCallback aksi) =>
      Material(
        color: latar,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                child: Text(judul,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              Text(ikon, style: const TextStyle(fontSize: 30)),
            ]),
          ),
        ),
      );

  Widget kartuTempat(Map<String, dynamic> t, int i) => GestureDetector(
        onTap: () {
          final lat = t['lat'];
          final lng = t['lng'];
          if (lat is num && lng is num) bukaPeta(lat, lng);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: _abu, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            emoji(emojiTempat(t)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((t['n'] ?? '').toString(),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w800)),
                  Text((t['a'] ?? 'Alamat belum disimpan').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
            tombol(Icons.edit_outlined, () => bukaTempat(setState, i)),
          ]),
        ),
      );

  List<Widget> daftarRiwayat() {
    String dua(int n) => n.toString().padLeft(2, '0');
    String pukul(DateTime d) => '${dua(d.hour)}:${dua(d.minute)}';
    final isi = <Widget>[];
    for (final r in riwayat.reversed) {
      final mm = r['m'];
      final ss = r['s'];
      if (mm is! num || ss is! num) continue;
      final a = DateTime.fromMillisecondsSinceEpoch(mm.toInt());
      final b = DateTime.fromMillisecondsSinceEpoch(ss.toInt());
      if (!DateUtils.isSameDay(a, hari)) continue;
      isi.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Icon(Icons.circle, size: 10, color: ungu),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(pukul(a), style: const TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                final lat = r['lat'];
                final lng = r['lng'];
                if (lat is num && lng is num) bukaPeta(lat, lng);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: _abu, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((r['a'] ?? '').toString(),
                        style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(
                      '${pukul(a)}-${pukul(b)} | ${lama(b.difference(a).inMinutes)}',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ));
    }
    if (isi.isEmpty) {
      isi.add(const Padding(
          padding: EdgeInsets.all(16), child: Text('Belum ada riwayat')));
    }
    return isi;
  }

  Widget panel(ScrollController c) {
    final list = tempat;
    final aktif = [
      list.any((x) => x['on'] == true),
      data['cepaton'] == true,
      data['baton'] == true,
      data['dekaton'] == true,
    ].where((x) => x).length;
    final sini = diTempat;
    final hariIni = DateUtils.isSameDay(hari, DateTime.now());
    return Material(
      color: Colors.white,
      elevation: 10,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ListView(
        controller: c,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(5)),
            ),
          ),
          Row(children: [
            avatar(22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(namaku,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: segarkan,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        _ikonCuaca(),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '$cuaca | ${TimeOfDay.now().format(context)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF6B7280)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            tombol(Icons.refresh_rounded, segarkan),
          ]),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              info(
                  masalah == null
                      ? ikonHp(22)
                      : const Icon(Icons.location_off_rounded,
                          size: 22, color: Color(0xFFEF4444)),
                  masalah ?? lalu),
              info(
                  AnimatedBuilder(
                    animation: denyut,
                    builder: (_, __) {
                      final isi = baterai ?? 100;
                      // Saat dicas, isi baterai naik berulang.
                      return ikonBaterai(
                          22,
                          mengisi
                              ? (isi + (100 - isi) * denyut.value).round()
                              : isi,
                          mengisi);
                    },
                  ),
                  '${baterai ?? '--'}%'),
              info(ikonSinyal(22, online), sinyal),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: tekanAlamat,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                  color: _abu, borderRadius: BorderRadius.circular(18)),
              child: CustomPaint(
                painter: _Motif(),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    const Icon(Icons.location_on_rounded,
                        color: ungu, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(alamat,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF4B5563))),
                    ),
                    const SizedBox(width: 10),
                    tombol(Icons.add_rounded, () => bukaTempat(setState)),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF0F5),
                borderRadius: BorderRadius.circular(22)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('Perlindungan aman',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF1ECFF),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('$aktif/4 Aktif',
                        style: const TextStyle(
                            fontSize: 11,
                            color: ungu,
                            fontWeight: FontWeight.w700)),
                  ),
                  const Spacer(),
                  tombol(Icons.notifications_none_rounded, kustom),
                ]),
                if (sini != null)
                  Text(
                      'Di ${(sini['n'] ?? '').toString()}, ${tinggal.toLowerCase()} | ${TimeOfDay.now().format(context)}',
                      style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 12),
                Row(children: [
                  kotakKecil(emoji('📍'), 'Tempat',
                      'Pengaturan ${list.length}', peringatanTempat),
                  kotakKecil(
                      emoji('🚗'),
                      'Kecepatan',
                      data['cepaton'] == true
                          ? '${angka('cepat', 100).round()} km/h'
                          : 'Atur',
                      kecepatan,
                      pil: data['cepaton'] != true),
                  kotakKecil(
                      ikonBaterai(28, baterai ?? 100, mengisi),
                      'Baterai',
                      data['baton'] == true ? 'Memungkinkan' : 'Atur',
                      kustom,
                      pil: data['baton'] != true),
                  kotakKecil(emoji('📏'), 'Terdekat',
                      '${angka('dekat', 300).round()} m', terdekat),
                ]),
                Center(
                  child: TextButton(
                    onPressed: kustom,
                    child: const Text('Kustomisasi Perlindungan >',
                        style: TextStyle(color: ungu, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 2.3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              kotak(const Color(0xFFFEF9C3), '🗺️', 'Tampilan Jalan',
                  tampilanJalan),
              kotak(const Color(0xFFEDE9FE), '🕘', 'Sejarah sepanjang hari',
                  () {
                setState(() => hari = DateTime.now());
                pesan('Riwayat hari ini ada di bawah');
              }),
              kotak(const Color(0xFFE0F2FE), '😴', 'Laporan tidur', tidur),
              kotak(const Color(0xFFDCFCE7), '📊', 'Laporan harian', segera),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < list.length; i++) kartuTempat(list[i], i),
          Row(children: [
            const Expanded(
              child: Text('Riwayat Lokasi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            tombol(Icons.filter_alt_outlined, () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: hari,
                  firstDate: DateTime(2025, 12, 1),
                  lastDate: DateTime.now());
              if (d != null && mounted) setState(() => hari = d);
            }),
          ]),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            padding: const EdgeInsets.all(10),
            width: double.infinity,
            decoration: BoxDecoration(
                color: const Color(0xFFF1ECFF),
                borderRadius: BorderRadius.circular(12)),
            child: Text(
              '${hari.day} ${_bulan[hari.month - 1]}${hariIni ? ' Hari ini' : ''}',
              style: const TextStyle(color: ungu, fontSize: 13),
            ),
          ),
          ...daftarRiwayat(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final atas = MediaQuery.of(context).padding.top;
    final titik =
        pos == null ? null : LatLng(pos!.latitude, pos!.longitude);
    final daftar = tempat;

    return Scaffold(
      body: LayoutBuilder(builder: (_, ukuran) {
        final badan = ukuran.maxHeight;
        final jarakBawah = badan * 0.45;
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
              markers: {
                if (titik != null && ikonAku != null)
                  Marker(
                    markerId: const MarkerId('aku'),
                    position: titik,
                    icon: ikonAku!,
                    anchor: const Offset(0.5, 0.5),
                    consumeTapEvents: true,
                  ),
                if (_posisiPasangan != null)
                  Marker(
                    markerId: const MarkerId('pasangan'),
                    position: _posisiPasangan!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueAzure),
                    infoWindow: InfoWindow(
                        title: _namaPasanganLokasi.isEmpty
                            ? 'Pasangan'
                            : _namaPasanganLokasi),
                  ),
              },
              circles: {
                for (var i = 0; i < daftar.length; i++)
                  if (daftar[i]['lat'] is num && daftar[i]['lng'] is num)
                    Circle(
                      circleId: CircleId('t$i'),
                      center: LatLng((daftar[i]['lat'] as num).toDouble(),
                          (daftar[i]['lng'] as num).toDouble()),
                      radius: daftar[i]['r'] is num
                          ? (daftar[i]['r'] as num).toDouble()
                          : 100,
                      fillColor: const Color(0x1A8B6CF6),
                      strokeColor: ungu,
                      strokeWidth: 1,
                    ),
                if (titik != null)
                  Circle(
                    circleId: const CircleId('aku'),
                    center: titik,
                    radius: 60,
                    fillColor: const Color(0x338B6CF6),
                    strokeColor: Colors.white,
                    strokeWidth: 2,
                  ),
              },
            ),
          ),
          // Lapisan Animasi Cuaca Real-Time di atas peta
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: denyut,
                builder: (_, __) => CustomPaint(
                  painter: _EfekCuaca(kodeCuaca, denyut.value),
                ),
              ),
            ),
          ),
          // Animasi penanda hanya tampil saat peta diam. Saat digeser,
          // marker asli di peta yang terlihat.
          if (titik != null && letak != null && !bergeser)
            Positioned(
              left: letak!.dx - 90,
              top: letak!.dy - 110,
              width: 180,
              height: 220,
              child: IgnorePointer(child: penanda()),
            ),
          Positioned(
            top: atas + 10,
            left: 14,
            child: tombol(Icons.arrow_back_ios_new_rounded,
                () => Navigator.pop(context)),
          ),
          Positioned(
            top: atas + 10,
            right: 14,
            child: Row(children: [
              tombol(Icons.route_rounded, keSaya),
              const SizedBox(width: 10),
              tombol(Icons.headset_mic_outlined, kustom),
            ]),
          ),
          ValueListenableBuilder<double>(
            valueListenable: tinggi,
            builder: (_, besarPanel, __) => Positioned.fill(
              child: Stack(children: [
                if (besarPanel < 0.65) ...[
                  Positioned(
                    left: 14,
                    bottom: badan * besarPanel + 14,
                    child: tombol(Icons.streetview_rounded, tampilanJalan),
                  ),
                  Positioned(
                    right: 14,
                    bottom: badan * besarPanel + 14,
                    child: tombol(Icons.layers_outlined, lapisan),
                  ),
                ],
              ]),
            ),
          ),
          NotificationListener<DraggableScrollableNotification>(
            onNotification: (n) {
              tinggi.value = n.extent;
              return false;
            },
            child: DraggableScrollableSheet(
              initialChildSize: 0.45,
              minChildSize: 0.25,
              maxChildSize: 1 - (atas + 56) / badan,
              builder: (_, c) => panel(c),
            ),
          ),
          ValueListenableBuilder<double>(
            valueListenable: tinggi,
            builder: (_, besarPanel, __) => besarPanel <= 0.8
                ? const SizedBox.shrink()
                : Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: atas + 56,
                      color: Colors.white,
                      padding: EdgeInsets.only(top: atas),
                      child: Row(children: [
                        const BackButton(),
                        const Expanded(
                          child: Text('Lokasi',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                        IconButton(
                          onPressed: kustom,
                          icon: const Icon(Icons.notifications_none_rounded),
                        ),
                      ]),
                    ),
                  ),
          ),
        ]);
      }),
    );
  }
}

class _Motif extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final cat = Paint()
      ..color = const Color(0xFFDDF3E4)
      ..strokeWidth = 14;
    canvas.drawLine(Offset(s.width * 0.6, 0), Offset(s.width, s.height), cat);
    canvas.drawLine(Offset(s.width, 0), Offset(s.width * 0.7, s.height),
        cat..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Motif lama) => false;
}

class _Busur extends CustomPainter {
  final double isi;
  _Busur(this.isi);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(12);
    final cat = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 22
      ..color = const Color(0xFFEDE7FF);
    canvas.drawArc(r, math.pi * 0.75, math.pi * 1.5, false, cat);
    canvas.drawArc(
        r, math.pi * 0.75, math.pi * 1.5 * isi, false, cat..color = ungu);
  }

  @override
  bool shouldRepaint(_Busur lama) => lama.isi != isi;
}

class _EfekCuaca extends CustomPainter {
  final int kode;
  final double t;

  _EfekCuaca(this.kode, this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final areaTinggi = s.height * 0.55;

    if (kode == 0) {
      final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
      final center = Offset(s.width * 0.85, areaTinggi * 0.18);
      final r = 90.0 + pulse * 18.0;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE68A).withValues(alpha: 0.32 + pulse * 0.1),
            const Color(0xFFFDE68A).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, paint);
      return;
    }

    if (kode <= 48) {
      final awanPaint = Paint()
        ..color = Colors.white.withValues(alpha: kode <= 3 ? 0.35 : 0.48);
      for (var i = 0; i < 3; i++) {
        final base = (t + i * 0.34) % 1.0;
        final x = -90.0 + base * (s.width + 180.0);
        final y = 36.0 + (i * 42.0);
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: 110, height: 34),
            awanPaint);
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x + 28, y - 10), width: 64, height: 28),
            awanPaint);
      }
      return;
    }

    final hujanPaint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.32)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 24; i++) {
      final seedX = ((i * 53) % 100) / 100.0;
      final speed = 1.0 + (i % 3) * 0.25;
      final yNorm = (t * speed + (i * 0.17)) % 1.0;
      final x = seedX * s.width - yNorm * 22.0;
      final y = yNorm * areaTinggi;
      canvas.drawLine(Offset(x, y), Offset(x - 6, y + 16), hujanPaint);
    }

    if (kode >= 95 && t > 0.92) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, s.width, areaTinggi),
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
    }
  }

  @override
  bool shouldRepaint(_EfekCuaca lama) => lama.t != t || lama.kode != kode;
}
