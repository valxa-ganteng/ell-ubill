import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _abu = Color(0xFFF6F6F6);
const _gelap = Color(0xFF333333);

class LokasiPage extends StatefulWidget {
  const LokasiPage({super.key});
  @override
  State<LokasiPage> createState() => _LokasiState();
}

class _LokasiState extends State<LokasiPage> {
  Map<String, dynamic> data = {};
  Map<String, dynamic> profil = {};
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
      data = Map<String, dynamic>.from(jsonDecode(p.getString('lokasi') ?? '{}'));
      profil = Map<String, dynamic>.from(jsonDecode(p.getString('profil') ?? '{}'));
    });
  }

  void simpan() {
    prefs?.setString('lokasi', jsonEncode(data));
  }

  String get nama {
    final n = (profil['p_nama'] ?? '') as String;
    return n.isEmpty ? 'Pasangan' : n;
  }

  List<Map<String, dynamic>> get tempat =>
      List<Map<String, dynamic>>.from((data['tempat'] ?? []) as List);

  double angka(String k, double awal) => ((data[k] ?? awal) as num).toDouble();

  void segera() {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Segera hadir')));
  }

  Future<void> halaman(String judul, List<Widget> Function(StateSetter) isi) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => StatefulBuilder(
                builder: (c, set) => Scaffold(
                      appBar: AppBar(title: Text(judul)),
                      body: ListView(padding: const EdgeInsets.all(16), children: isi(set)),
                    ))));
    if (mounted) setState(() {});
  }

  Widget saklar(String k, String judul, String isi, StateSetter set) => Card(
        elevation: 0,
        color: _abu,
        child: SwitchListTile(
          title: Text(judul),
          subtitle: Text(isi),
          value: data[k] == true,
          onChanged: (v) {
            set(() => data[k] = v);
            simpan();
          },
        ),
      );

  Widget menu(IconData ikon, String judul, String isi, VoidCallback aksi) => Card(
        elevation: 0,
        color: _abu,
        child: ListTile(
          leading: Icon(ikon),
          title: Text(judul),
          subtitle: Text(isi),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: aksi,
        ),
      );

  Widget besar(String nilai, String satuan) => Column(children: [
        Text(nilai, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
        Text(satuan, style: const TextStyle(fontSize: 18)),
      ]);

  void kecepatan() => halaman('Peringatan kecepatan', (set) {
        final v = angka('cepat', 100);
        return [
          Text('Beri tahu saya saat $nama melebihi kecepatan', textAlign: TextAlign.center),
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
          Text('Beri tahu saya saat $nama berada dalam ${v.round()} meter darimu',
              textAlign: TextAlign.center),
          const SizedBox(height: 32),
          besar('${v.round()}', 'meter'),
          Slider(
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
          saklar('dekatOn', 'Pengingat terdekat', 'Aktif setelah tersambung', set),
        ];
      });

  String jam(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Widget waktu(String k, int awal, IconData ikon, String judul, StateSetter set) {
    final m = (data[k] ?? awal) as int;
    return Expanded(
      child: InkWell(
        onTap: () async {
          final t = await showTimePicker(
              context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
          if (t != null) {
            set(() => data[k] = t.hour * 60 + t.minute);
            simpan();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Icon(ikon),
            Text(judul),
            Text(jam(m), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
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
          const Icon(Icons.bedtime_outlined, size: 72),
          const SizedBox(height: 24),
          const Text('Tujuan tidur saya', style: TextStyle(fontSize: 18)),
          Card(
            elevation: 0,
            color: _abu,
            child: Row(children: [
              waktu('tidur', 1380, Icons.bed_outlined, 'Waktu tidur', set),
              waktu('bangun', 420, Icons.wb_sunny_outlined, 'Waktu bangun', set),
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
          saklar('laporTidur', 'Laporan tidur', 'Saat laporan pasangan siap', set),
        ];
      });

  Future<void> tambahTempat(StateSetter set) async {
    var teks = '';
    final hasil = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tempat baru'),
        content: TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Rumah, Sekolah, Kantor'),
            onChanged: (v) => teks = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, teks.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (hasil == null || hasil.isEmpty) return;
    set(() => data['tempat'] = [...tempat, {'n': hasil, 'on': true}]);
    simpan();
  }

  void peringatanTempat() => halaman('Peringatan Lokasi', (set) {
        final list = tempat;
        return [
          Text('Tambahkan tempat favorit untuk tahu saat $nama tiba atau berangkat.'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
              onPressed: () => tambahTempat(set),
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Tambahkan tempat baru')),
          const Text('Tekan lama untuk menghapus', textAlign: TextAlign.center),
          for (var i = 0; i < list.length; i++)
            Card(
              elevation: 0,
              color: _abu,
              child: ListTile(
                leading: const Icon(Icons.home_outlined),
                title: Text(list[i]['n'] as String),
                trailing: IconButton(
                  icon: Icon(list[i]['on'] == true
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined),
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

  void kustom() => halaman('Perlindungan', (set) => [
        menu(Icons.directions_car_outlined, 'Peringatan kecepatan',
            'Batas ${angka('cepat', 100).round()} km/h', kecepatan),
        menu(Icons.home_outlined, 'Peringatan Lokasi', 'Tiba atau meninggalkan tempat',
            peringatanTempat),
        menu(Icons.favorite_outline_rounded, 'Peringatan Sekitar',
            'Jarak ${angka('dekat', 300).round()} meter', terdekat),
        menu(Icons.bedtime_outlined, 'Peringatan Tidur', 'Tidur, bangun, begadang', tidur),
        saklar('batOn', 'Peringatan Baterai Lemah', 'Di bawah 20%', set),
      ]);

  Widget bulat(IconData ikon, String judul, String isi, VoidCallback aksi) => Expanded(
        child: InkWell(
          onTap: aksi,
          child: Column(children: [
            CircleAvatar(
                radius: 26, backgroundColor: Colors.white, child: Icon(ikon, color: _gelap)),
            const SizedBox(height: 6),
            Text(judul, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            Text(isi, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );

  Widget kotak(IconData ikon, String judul, VoidCallback aksi) => Card(
        elevation: 0,
        color: _abu,
        child: InkWell(
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                  child: Text(judul, style: const TextStyle(fontWeight: FontWeight.w700))),
              Icon(ikon, size: 32),
            ]),
          ),
        ),
      );

  Widget info(IconData ikon, String teks) =>
      Row(children: [Icon(ikon, size: 20), const SizedBox(width: 4), Text(teks)]);

  Widget tombolPeta(IconData ikon) => IconButton.filled(
      style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _gelap),
      onPressed: segera,
      icon: Icon(ikon));

  Widget panel(ScrollController c) {
    final foto = (profil['p_foto'] ?? '') as String;
    final ada = foto.isNotEmpty && File(foto).existsSync();
    return Container(
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16)]),
      child: ListView(controller: c, padding: const EdgeInsets.all(16), children: [
        const Center(child: SizedBox(width: 48, child: Divider(thickness: 4))),
        Row(children: [
          CircleAvatar(
              backgroundColor: _abu,
              backgroundImage: ada ? FileImage(File(foto)) : null,
              child: ada ? null : const Icon(Icons.person_outline_rounded)),
          const SizedBox(width: 8),
          Text(nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          ActionChip(
              avatar: const Icon(Icons.cloud_outlined),
              label: const Text('Cuaca'),
              onPressed: segera),
          const Spacer(),
          IconButton(onPressed: segera, icon: const Icon(Icons.sync_rounded)),
        ]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          info(Icons.smartphone_rounded, '--'),
          info(Icons.battery_charging_full_rounded, '--%'),
          info(Icons.signal_cellular_alt_rounded, '--'),
        ]),
        menu(Icons.place_outlined, 'Alamat', 'Belum tersambung', segera),
        const Divider(height: 24),
        Card(
          elevation: 0,
          color: _abu,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              const Row(children: [
                Text('Perlindungan aman',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bulat(Icons.home_outlined, 'Tempat', '${tempat.length}', peringatanTempat),
                bulat(Icons.directions_car_outlined, 'Kecepatan', 'Atur', kecepatan),
                bulat(Icons.battery_2_bar_rounded, 'Baterai',
                    data['batOn'] == true ? 'Aktif' : 'Mati', kustom),
                bulat(Icons.push_pin_outlined, 'Terdekat', '--', terdekat),
              ]),
              TextButton(onPressed: kustom, child: const Text('Kustomisasi Perlindungan  >')),
            ]),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          childAspectRatio: 2.2,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            kotak(Icons.streetview_rounded, 'Tampilan Jalan', segera),
            kotak(Icons.map_outlined, 'Sejarah sepanjang hari', segera),
            kotak(Icons.bedtime_outlined, 'Laporan tidur', tidur),
            kotak(Icons.assignment_outlined, 'Laporan harian', segera),
          ],
        ),
        const Divider(height: 24),
        const Text('Riwayat Lokasi',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada riwayat')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Lokasi'), centerTitle: true),
        body: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(children: [
                Container(
                    color: _abu,
                    alignment: const Alignment(0, -0.6),
                    child: const Text('Peta segera hadir')),
                Positioned(top: 12, left: 12, child: tombolPeta(Icons.streetview_rounded)),
                Positioned(top: 12, right: 12, child: tombolPeta(Icons.layers_outlined)),
                DraggableScrollableSheet(
                    initialChildSize: 0.45,
                    minChildSize: 0.25,
                    maxChildSize: 1,
                    builder: (_, c) => panel(c)),
              ]),
      );
}

class _Busur extends CustomPainter {
  final double isi;
  _Busur(this.isi);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(12);
    final cat = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..color = const Color(0xFFE5E5E5);
    canvas.drawArc(r, pi * 0.75, pi * 1.5, false, cat);
    canvas.drawArc(r, pi * 0.75, pi * 1.5 * isi, false, cat..color = _gelap);
  }

  @override
  bool shouldRepaint(_Busur lama) => lama.isi != isi;
}
