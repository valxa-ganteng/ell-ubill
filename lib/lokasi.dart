import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'lapisan.dart';

const _abu = Color(0xFFF6F6F8);
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

class LokasiPage extends StatefulWidget {
  const LokasiPage({super.key});
  @override
  State<LokasiPage> createState() => _LokasiState();
}

class _LokasiState extends State<LokasiPage> with WidgetsBindingObserver {
  Map<String, dynamic> data = {};
  Map<String, dynamic> profil = {};
  SharedPreferences? prefs;

  final peta = MapController();
  bool petaSiap = false;
  bool satelit = false;
  bool bagi = false;
  Position? pos;
  LatLng? titikAlamat;
  String alamat = 'Mencari alamat...';
  String cuaca = 'Cuaca';
  int? baterai;
  bool mengisi = false;
  bool online = true;
  String sinyal = '--';
  DateTime? diperbarui;
  DateTime hari = DateTime.now();
  double tinggi = 0.45;
  int hitung = 0;
  StreamSubscription<Position>? aliran;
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
    aliranBaterai?.cancel();
    aliranSinyal?.cancel();
    detak?.cancel();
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
    setState(() {
      prefs = p;
      data = Map<String, dynamic>.from(
          jsonDecode(p.getString('lokasi') ?? '{}'));
      profil = Map<String, dynamic>.from(
          jsonDecode(p.getString('profil') ?? '{}'));
      satelit = p.getBool('satelit') ?? false;
      bagi = p.getBool('bagiLokasi') ?? false;
    });
    aliranBaterai =
        Battery().onBatteryStateChanged.listen((_) => cekHp(), onError: (_) {});
    aliranSinyal = Connectivity()
        .onConnectivityChanged
        .listen((_) => cekHp(), onError: (_) {});
    detak = Timer.periodic(const Duration(seconds: 5), (_) {
      hitung++;
      if (hitung % 6 == 0 && pos != null) catat(pos!);
      cekHp();
    });
    cekHp();
    mulai();
  }

  Future<void> cekHp() async {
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
      if (!mounted) return;
      final baruOnline = ada && !online;
      setState(() {
        baterai = b;
        mengisi = keadaan == BatteryState.charging ||
            keadaan == BatteryState.full;
        online = ada;
        sinyal = !ada
            ? 'Offline'
            : s.contains(ConnectivityResult.wifi)
                ? 'WiFi'
                : 'Cell';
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
      var izin = await Geolocator.checkPermission();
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
    final t = LatLng(p.latitude, p.longitude);
    if (pertama && petaSiap) peta.move(t, 16.5);
    if (titikAlamat == null || jarak(titikAlamat!, t) > 30) {
      titikAlamat = t;
      cariAlamat(t);
      cariCuaca(t);
    }
    catat(p);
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
      setState(() => alamat = (j['display_name'] ?? 'Alamat tidak ditemukan'));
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
                  : 'Hujan';
      if (mounted) setState(() => cuaca = '$teks $suhu°');
    } catch (_) {}
  }

  List<Map<String, dynamic>> get riwayat =>
      List<Map<String, dynamic>>.from((data['riwayat'] ?? []) as List);

  void catat(Position p) {
    if (!bagi || !mounted) return;
    final kini = DateTime.now();
    final r = riwayat;
    final t = LatLng(p.latitude, p.longitude);
    final lanjut = r.isNotEmpty &&
        kini
                .difference(DateTime.fromMillisecondsSinceEpoch(r.last['s']))
                .inMinutes <
            3 &&
        jarak(LatLng(r.last['lat'], r.last['lng']), t) < 100;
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
    final n = (profil['p_nama'] ?? '') as String;
    return n.isEmpty ? 'Pasangan' : n;
  }

  String get namaku {
    final n = (profil['a_nama'] ?? '') as String;
    return n.isEmpty ? 'Aku' : n;
  }

  List<Map<String, dynamic>> get tempat =>
      List<Map<String, dynamic>>.from((data['tempat'] ?? []) as List);

  Map<String, dynamic>? get diTempat {
    if (pos == null) return null;
    final t = LatLng(pos!.latitude, pos!.longitude);
    for (final x in tempat) {
      if (x['lat'] != null && jarak(LatLng(x['lat'], x['lng']), t) < 100) {
        return x;
      }
    }
    return null;
  }

  String lama(int menit) => menit < 60
      ? '${menit}m'
      : menit < 1440
          ? '${menit ~/ 60}j'
          : '${menit ~/ 1440}d';

  String get tinggal {
    final r = riwayat;
    if (pos == null || r.isEmpty) return 'Mencari...';
    return 'Tinggal ${lama((r.last['s'] - r.last['m']) ~/ 60000)}';
  }

  double angka(String k, double awal) =>
      ((data[k] ?? awal) as num).toDouble();

  void pesan(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  void segera() => pesan('Segera hadir');

  Future<void> buka(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> bukaPeta(double lat, double lng) =>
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

  Future<void> halaman(
      String judul, List<Widget> Function(StateSetter) isi) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => StatefulBuilder(
                builder: (c, set) => Scaffold(
                      appBar: AppBar(title: Text(judul)),
                      body: ListView(
                          padding: const EdgeInsets.all(16),
                          children: isi(set)),
                    ))));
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

  Widget menu(IconData ikon, String judul, String isi, VoidCallback aksi) =>
      Card(
        elevation: 0,
        color: _abu,
        child: ListTile(
          leading: Icon(ikon, color: ungu),
          title: Text(judul),
          subtitle: Text(isi),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: aksi,
        ),
      );

  Widget besar(String nilai, String satuan) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text(nilai,
            style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
        Text(satuan, style: const TextStyle(fontSize: 18)),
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
              }),
          saklar('cepatOn', 'Notifikasi Push', 'Aktif setelah tersambung', set),
        ];
      });

  void terdekat() => halaman('Peringatan terdekat', (set) {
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
              }),
          const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text('300'), Text('1000')]),
          const SizedBox(height: 16),
          saklar('dekatOn', 'Pengingat terdekat', 'Aktif setelah tersambung',
              set),
        ];
      });

  String jam(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Widget waktu(String k, int awal, IconData ikon, String judul,
      StateSetter set) {
    final m = (data[k] ?? awal) as int;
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
                    const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }

  void tidur() => halaman('Pengaturan tidur', (set) {
        final a = (data['tidur'] ?? 1380) as int;
        final b = (data['bangun'] ?? 420) as int;
        final d = (b - a + 1440) % 1440;
        return [
          const Icon(Icons.bedtime_rounded, size: 72, color: ungu),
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
          menu(Icons.bed_outlined, '--', 'Waktu tidur', segera),
          menu(Icons.wb_sunny_outlined, '--', 'Waktu bangun', segera),
          const SizedBox(height: 24),
          const Text('Beri Tahu Saya', style: TextStyle(fontSize: 18)),
          saklar('ingatTidur', 'Waktunya tidur', 'Ingatkan aku', set),
          saklar('laporTidur', 'Laporan tidur', 'Saat laporan pasangan siap',
              set),
        ];
      });

  Future<String?> tanyaNama(String awal) {
    var teks = awal;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama tempat'),
        content: TextFormField(
            initialValue: awal,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'Rumah, Sekolah, Kantor'),
            onChanged: (v) => teks = v),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(c, teks.trim()),
              child: const Text('Simpan')),
        ],
      ),
    );
  }

  Future<void> tambahTempat(StateSetter set) async {
    final hasil = await tanyaNama('');
    if (hasil == null || hasil.isEmpty) return;
    set(() => data['tempat'] = [
          ...tempat,
          {
            'n': hasil,
            'on': true,
            if (pos != null) 'lat': pos!.latitude,
            if (pos != null) 'lng': pos!.longitude,
            if (pos != null) 'a': alamat,
          }
        ]);
    simpan();
  }

  void peringatanTempat() => halaman('Peringatan Lokasi', (set) {
        final list = tempat;
        return [
          const Text(
              'Tempat yang ditambahkan memakai posisimu sekarang. Tekan lama untuk menghapus.'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
              onPressed: () => tambahTempat(set),
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Tambahkan tempat baru')),
          for (var i = 0; i < list.length; i++)
            Card(
              elevation: 0,
              color: _abu,
              child: ListTile(
                leading: const Text('🏠', style: TextStyle(fontSize: 26)),
                title: Text(list[i]['n'] as String),
                trailing: IconButton(
                  icon: Icon(
                      list[i]['on'] == true
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                      color: ungu),
                  onPressed: () {
                    list[i]['on'] = list[i]['on'] != true;
                    set(() => data['tempat'] = list);
                    simpan();
                  },
                ),
                onLongPress: () {
                  list.removeAt(i);
                  set(() => data['tempat'] = list);
                  simpan();
                },
              ),
            ),
        ];
      });

  void kustom() => halaman(
      'Perlindungan',
      (set) => [
            menu(Icons.verified_user_rounded, 'Izin lokasi',
                'GPS, izin aplikasi, bagikan lokasi', bukaIzin),
            menu(Icons.speed_rounded, 'Peringatan kecepatan',
                'Batas ${angka('cepat', 100).round()} km/h', kecepatan),
            menu(Icons.home_rounded, 'Peringatan Lokasi',
                'Tiba atau meninggalkan tempat', peringatanTempat),
            menu(Icons.favorite_rounded, 'Peringatan Sekitar',
                'Jarak ${angka('dekat', 300).round()} meter', terdekat),
            menu(Icons.bedtime_rounded, 'Peringatan Tidur',
                'Tidur, bangun, begadang', tidur),
            saklar('batOn', 'Peringatan Baterai Lemah', 'Di bawah 20%', set),
          ]);

  BoxDecoration get bayang => BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(color: Color(0x22000000), blurRadius: 10)
          ]);

  Widget tombol(IconData ikon, VoidCallback aksi) => GestureDetector(
        onTap: aksi,
        child: Container(
          width: 48,
          height: 48,
          decoration: bayang.copyWith(borderRadius: BorderRadius.circular(24)),
          child: Icon(ikon, color: Colors.black87),
        ),
      );

  Widget bulat(Widget ikon, String judul, String isi, VoidCallback aksi) =>
      Expanded(
        child: InkWell(
          onTap: aksi,
          child: Column(children: [
            CircleAvatar(
                radius: 26, backgroundColor: Colors.white, child: ikon),
            const SizedBox(height: 6),
            Text(judul,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700)),
            Text(isi,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ]),
        ),
      );

  Widget kotak(Color latar, Color warna, IconData ikon, String judul,
          VoidCallback aksi) =>
      Material(
        color: latar,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                  child: Text(judul,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: warna, borderRadius: BorderRadius.circular(13)),
                child: Icon(ikon, color: Colors.white, size: 26),
              ),
            ]),
          ),
        ),
      );

  Widget info(Widget ikon, String teks) => Row(children: [
        ikon,
        const SizedBox(width: 6),
        Text(teks, style: const TextStyle(fontWeight: FontWeight.w700)),
      ]);

  String get lalu {
    if (!online) return 'offline';
    if (pos == null || diperbarui == null) return 'di app ini';
    final m = DateTime.now().difference(diperbarui!).inMinutes;
    return m < 1 ? 'di app ini' : '$m mnt lalu';
  }

  ImageProvider? get fotoku {
    final f = (profil['a_foto'] ?? '') as String;
    return f.isNotEmpty && File(f).existsSync() ? FileImage(File(f)) : null;
  }

  Widget kartuTempat(Map<String, dynamic> t) => GestureDetector(
        onTap: () {
          if (t['lat'] != null) bukaPeta(t['lat'], t['lng']);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: _abu, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: const Color(0xFFFFE0E9),
                  borderRadius: BorderRadius.circular(14)),
              child: const Text('🏠', style: TextStyle(fontSize: 28)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t['n'],
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(t['a'] ?? 'Alamat belum disimpan',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ]),
            ),
            tombol(Icons.edit_outlined, () async {
              final baru = await tanyaNama(t['n']);
              if (baru == null || baru.isEmpty || !mounted) return;
              final list = tempat;
              final i = list.indexWhere(
                  (x) => x['n'] == t['n'] && x['lat'] == t['lat']);
              if (i < 0) return;
              list[i]['n'] = baru;
              setState(() => data['tempat'] = list);
              simpan();
            }),
          ]),
        ),
      );

  List<Widget> daftarRiwayat() {
    String dua(int n) => n.toString().padLeft(2, '0');
    String pukul(DateTime d) => '${dua(d.hour)}:${dua(d.minute)}';
    final isi = <Widget>[];
    for (final r in riwayat.reversed) {
      final a = DateTime.fromMillisecondsSinceEpoch(r['m']);
      final b = DateTime.fromMillisecondsSinceEpoch(r['s']);
      if (!DateUtils.isSameDay(a, hari)) continue;
      isi.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 48, child: Text(pukul(a))),
          Expanded(
            child: GestureDetector(
              onTap: () => bukaPeta(r['lat'], r['lng']),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: _abu, borderRadius: BorderRadius.circular(22)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r['a'] ?? '', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 6),
                      Text(
                          '${pukul(a)}-${pukul(b)} | ${lama(b.difference(a).inMinutes)}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                    ]),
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
      data['cepatOn'] == true,
      data['batOn'] == true,
      data['dekatOn'] == true,
    ].where((x) => x).length;
    final sini = diTempat;
    final hariIni = DateUtils.isSameDay(hari, DateTime.now());

    return Container(
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16)]),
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
              CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFEDE7FF),
                  backgroundImage: fotoku,
                  child: fotoku == null
                      ? const Icon(Icons.face_rounded, color: ungu)
                      : null),
              const SizedBox(width: 8),
              Flexible(
                child: Text(namaku,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                    color: const Color(0xFFE6F4FF),
                    borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  const Icon(Icons.wb_cloudy_rounded,
                      size: 18, color: Color(0xFF4FB3F6)),
                  const SizedBox(width: 4),
                  Text('$cuaca | ${TimeOfDay.now().format(context)}',
                      style: const TextStyle(fontSize: 12)),
                ]),
              ),
              const Spacer(),
              IconButton(
                  onPressed: () {
                    titikAlamat = null;
                    cekHp();
                    mulai();
                  },
                  icon: const Icon(Icons.sync_rounded)),
            ]),
            const SizedBox(height: 10),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  info(ikonHp(22), lalu),
                  info(ikonBaterai(22, baterai ?? 100, mengisi),
                      '${baterai ?? '--'}%'),
                  info(ikonSinyal(22, online), sinyal),
                ]),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: tekanAlamat,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(22)),
                child: CustomPaint(
                  painter: _Motif(),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Expanded(
                          child: Text(alamat,
                              style: const TextStyle(fontSize: 13))),
                      const SizedBox(width: 10),
                      const CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Text('🏠', style: TextStyle(fontSize: 20))),
                    ]),
                  ),
                ),
              ),
            ),
            const Divider(height: 28),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFEFF6),
                  borderRadius: BorderRadius.circular(26)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Text('Perlindungan aman',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: const Color(0xFFE6DCFF),
                            borderRadius: BorderRadius.circular(8)),
                        child: Text('$aktif/4 Aktif',
                            style: const TextStyle(
                                fontSize: 12,
                                color: ungu,
                                fontWeight: FontWeight.w700)),
                      ),
                      const Spacer(),
                      tombol(Icons.notifications_none_rounded, kustom),
                    ]),
                    if (sini != null)
                      Text(
                          'Di ${sini['n']}, ${tinggal.toLowerCase()} | ${TimeOfDay.now().format(context)}',
                          style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 14),
                    Row(children: [
                      bulat(
                          const Icon(Icons.home_rounded,
                              color: Color(0xFFFF6F91), size: 28),
                          'Tempat',
                          '${list.length}',
                          peringatanTempat),
                      bulat(ikonKecepatan(30), 'Kecepatan',
                          '${angka('cepat', 100).round()}', kecepatan),
                      bulat(
                          ikonBaterai(28, baterai ?? 100, mengisi),
                          'Baterai',
                          data['batOn'] == true ? 'Aktif' : 'Mati',
                          kustom),
                      bulat(
                          const Icon(Icons.favorite_rounded,
                              color: Color(0xFFFF5C7A), size: 28),
                          'Terdekat',
                          '${angka('dekat', 300).round()} m',
                          terdekat),
                    ]),
                    Center(
                      child: TextButton(
                          onPressed: kustom,
                          child: const Text('Kustomisasi Perlindungan >',
                              style: TextStyle(color: ungu))),
                    ),
                  ]),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 2.1,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                kotak(const Color(0xFFFFF3C4), const Color(0xFFFFB300),
                    Icons.streetview_rounded, 'Tampilan Jalan', tampilanJalan),
                kotak(const Color(0xFFFFE5DC), const Color(0xFFFF7A59),
                    Icons.map_rounded, 'Sejarah sepanjang hari', () {
                  setState(() => hari = DateTime.now());
                  pesan('Riwayat hari ini ada di bawah');
                }),
                kotak(const Color(0xFFD9F1FF), const Color(0xFF6C7CF6),
                    Icons.bedtime_rounded, 'Laporan tidur', tidur),
                kotak(const Color(0xFFDDF6E1), const Color(0xFF43B05C),
                    Icons.assignment_rounded, 'Laporan harian', segera),
              ],
            ),
            const Divider(height: 28),
            for (final t in list) kartuTempat(t),
            Row(children: [
              const Expanded(
                child: Text('Riwayat Lokasi',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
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
              padding: const EdgeInsets.all(12),
              width: double.infinity,
              decoration: BoxDecoration(
                  color: const Color(0xFFF0EBFF),
                  borderRadius: BorderRadius.circular(14)),
              child: Text(
                  '•  ${hari.day} ${_bulan[hari.month - 1]}${hariIni ? ' Hari ini' : ''}',
                  style: const TextStyle(color: ungu)),
            ),
            ...daftarRiwayat(),
          ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final layar = MediaQuery.of(context);
    final badan = layar.size.height;
    final atas = layar.padding.top;
    final titik =
        pos == null ? null : LatLng(pos!.latitude, pos!.longitude);

    return Scaffold(
      body: Stack(children: [
        FlutterMap(
          mapController: peta,
          options: MapOptions(
            initialCenter: titik ?? const LatLng(-6.9175, 107.6191),
            initialZoom: titik == null ? 12 : 16.5,
            onMapReady: () {
              petaSiap = true;
              if (pos != null) {
                peta.move(LatLng(pos!.latitude, pos!.longitude), 16.5);
              }
            },
          ),
          children: [
            TileLayer(
              key: ValueKey(satelit),
              urlTemplate: satelit ? petaSatelit : petaBiasa,
              userAgentPackageName: 'com.valxa.ellubill',
              retinaMode: RetinaMode.isHighDensity(context),
              maxNativeZoom: 19,
            ),
            if (titik != null)
              CircleLayer(circles: [
                CircleMarker(
                    point: titik,
                    radius: 60,
                    useRadiusInMeter: true,
                    color: const Color(0x448B6CF6),
                    borderColor: Colors.white,
                    borderStrokeWidth: 2),
              ]),
            if (titik != null)
              MarkerLayer(markers: [
                Marker(
                  point: titik,
                  width: 140,
                  height: 140,
                  child: Column(children: [
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: bayang,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.access_time_rounded,
                            size: 18, color: ungu),
                        const SizedBox(width: 6),
                        Text(tinggal,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                      ]),
                    ),
                    const SizedBox(height: 4),
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white,
                      child: CircleAvatar(
                          radius: 23,
                          backgroundColor: const Color(0xFFEDE7FF),
                          backgroundImage: fotoku,
                          child: fotoku == null
                              ? const Icon(Icons.face_rounded, color: ungu)
                              : null),
                    ),
                  ]),
                ),
              ]),
          ],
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
          child: tombol(Icons.dashboard_customize_outlined, kustom),
        ),
        if (tinggi < 0.65) ...[
          Positioned(
            left: 14,
            bottom: badan * tinggi + 14,
            child: tombol(Icons.streetview_rounded, tampilanJalan),
          ),
          Positioned(
            right: 14,
            bottom: badan * tinggi + 14,
            child: tombol(
                Icons.layers_outlined,
                () => panelLapisan(context, satelit: satelit, onSatelit: (v) {
                      setState(() => satelit = v);
                      prefs?.setBool('satelit', v);
                    })),
          ),
          Positioned(
            left: 72,
            bottom: badan * tinggi + 4,
            child: Text(kreditPeta,
                style: TextStyle(
                    fontSize: 9,
                    color: satelit ? Colors.white : Colors.black45)),
          ),
        ],
        NotificationListener<DraggableScrollableNotification>(
          onNotification: (n) {
            setState(() => tinggi = n.extent);
            return false;
          },
          child: DraggableScrollableSheet(
              initialChildSize: 0.45,
              minChildSize: 0.25,
              maxChildSize: 1 - (atas + 56) / badan,
              builder: (_, c) => panel(c)),
        ),
        if (tinggi > 0.8)
          Positioned(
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
                            fontSize: 20, fontWeight: FontWeight.w800))),
                IconButton(
                    onPressed: kustom,
                    icon: const Icon(Icons.dashboard_customize_outlined)),
              ]),
            ),
          ),
      ]),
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
    canvas.drawArc(r, pi * 0.75, pi * 1.5, false, cat);
    canvas.drawArc(r, pi * 0.75, pi * 1.5 * isi, false, cat..color = ungu);
  }

  @override
  bool shouldRepaint(_Busur lama) => lama.isi != isi;
}
