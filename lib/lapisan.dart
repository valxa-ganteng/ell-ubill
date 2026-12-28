import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:shared_preferences/shared_preferences.dart';

const ungu = Color(0xFFC1664B);
const kunciPeta = String.fromEnvironment('KUNCI_PETA');
const _osm = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const petaBiasa = kunciPeta == ''
    ? _osm
    : 'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}{r}.png?key=$kunciPeta';
const petaSatelit = kunciPeta == ''
    ? _osm
    : 'https://api.maptiler.com/maps/hybrid/256/{z}/{x}/{y}{r}.jpg?key=$kunciPeta';
const kreditPeta = kunciPeta == ''
    ? '© OpenStreetMap'
    : '© MapTiler © OpenStreetMap';

// ---------- IKON ----------
class _Lukis extends CustomPainter {
  final void Function(Canvas, Size) gambar;
  _Lukis(this.gambar);
  @override
  void paint(Canvas canvas, Size size) => gambar(canvas, size);
  @override
  bool shouldRepaint(_Lukis lama) => true;
}

Widget _ikon(double u, void Function(Canvas, Size) f) =>
    CustomPaint(size: Size(u, u), painter: _Lukis(f));

Paint _garis(Color warna, double tebal) => Paint()
  ..color = warna
  ..style = PaintingStyle.stroke
  ..strokeWidth = tebal
  ..strokeCap = StrokeCap.round;

Widget ikonKecepatan(double u) => _ikon(u, (c, s) {
      final w = s.width;
      const hijau = Color(0xFF22B573);
      final kotak = Rect.fromLTWH(w * .1, w * .1, w * .8, w * .8);
      final g = _garis(hijau, w * .12);
      c.drawArc(kotak, -0.63, 3.93, false, g);
      for (final a in [3.75, 4.42, 5.09]) {
        c.drawArc(kotak, a, 0.22, false, g);
      }
      c.drawLine(Offset(w * .5, w * .52), Offset(w * .68, w * .34), g);
      c.drawCircle(Offset(w * .5, w * .52), w * .1, Paint()..color = hijau);
    });

Widget ikonBaterai(double u, int level, bool mengisi) => _ikon(u, (c, s) {
      final w = s.width;
      final warna =
          level <= 20 && !mengisi ? const Color(0xFFFF5C5C) : ungu;
      final isi = Paint()..color = warna;
      c.drawRRect(
          RRect.fromLTRBR(
              w * .38, w * .02, w * .62, w * .16, Radius.circular(w * .05)),
          isi);
      final badan = RRect.fromLTRBR(
          w * .22, w * .14, w * .78, w * .96, Radius.circular(w * .14));
      final atas = w * .88 - w * .66 * (level.clamp(0, 100) / 100);
      c.drawRRect(
          RRect.fromLTRBR(
              w * .31, atas, w * .69, w * .88, Radius.circular(w * .07)),
          Paint()..color = warna.withAlpha(90));
      c.drawRRect(badan, _garis(warna, w * .09));
      if (mengisi) {
        final petir = Path()
          ..moveTo(w * .55, w * .27)
          ..lineTo(w * .36, w * .59)
          ..lineTo(w * .49, w * .59)
          ..lineTo(w * .44, w * .83)
          ..lineTo(w * .65, w * .49)
          ..lineTo(w * .51, w * .49)
          ..close();
        c.drawPath(petir, isi);
      }
    });

Widget ikonSinyal(double u, bool online) => _ikon(u, (c, s) {
      final w = s.width;
      final warna = online ? ungu : Colors.black26;
      final isi = Paint()..color = warna;
      for (var i = 0; i < 3; i++) {
        c.drawRRect(
            RRect.fromLTRBR(w * (.28 + i * .24), w * (.56 - i * .22),
                w * (.43 + i * .24), w * .9, Radius.circular(w * .07)),
            isi);
      }
      c.drawCircle(Offset(w * .08, w * .66), w * .08, isi);
      c.drawCircle(Offset(w * .08, w * .84), w * .08, isi);
    });

Widget ikonHp(double u) => _ikon(u, (c, s) {
      final w = s.width;
      const warna = Color(0xFF8E8E99);
      c.drawRRect(
          RRect.fromLTRBR(
              w * .22, w * .08, w * .78, w * .92, Radius.circular(w * .15)),
          _garis(warna, w * .1));
      c.drawLine(Offset(w * .42, w * .76), Offset(w * .58, w * .76),
          _garis(warna, w * .09));
    });

// ---------- PANEL IZIN SAAT MASUK ----------
Future<bool> mintaIzinAwal(BuildContext context) async {
  Widget kartu(IconData i, String judul, String isi) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: const Color(0xFFF6F7F9),
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(i, size: 34, color: ungu),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(isi,
                      style: const TextStyle(
                          fontSize: 13, color: Colors.black54)),
                ]),
          ),
        ]),
      );

  final lanjut = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (c) => Container(
      height: MediaQuery.of(c).size.height * .92,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Color(0xFFE9E4FF), Colors.white]),
      ),
      child: SafeArea(
        top: false,
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
                onPressed: () => Navigator.pop(c, false),
                icon: const Icon(Icons.close_rounded)),
          ),
          const Text('Aktifkan izin untuk menggunakan peta bersama',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              kartu(Icons.location_on_rounded, 'Lokasi',
                  'Lihat lokasi satu sama lain dan dapatkan peringatan kedatangan.'),
              kartu(Icons.directions_run_rounded, 'Gerakan & Kebugaran',
                  'Bagikan pembaruan pergerakan, berkendara, dan tidur.'),
              kartu(Icons.notifications_none_rounded, 'Pemberitahuan',
                  'Dapatkan peringatan tentang lokasi dan aktivitas pasanganmu.'),
              kartu(Icons.battery_full_rounded, 'Optimasi Baterai',
                  'Pastikan status tersinkronisasi secara instan dan notifikasi tetap andal.'),
            ]),
          ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: ungu),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Lanjut',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 10),
          const Text('🛡️ Kamu dapat mengubah izin kapan saja di Pengaturan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black45)),
          TextButton(
            onPressed: () => showDialog<void>(
              context: c,
              builder: (d) => const AlertDialog(
                title: Text('Kebijakan Privasi'),
                content: Text(
                    'Aplikasi pribadi untuk berdua. Lokasi dipakai untuk peta, alamat, dan cuaca, lewat layanan Google, OpenStreetMap, MapTiler, dan Open-Meteo. Berbagi lokasi bisa dimatikan kapan saja.'),
              ),
            ),
            child: const Text('Kebijakan Privasi',
                style: TextStyle(color: ungu)),
          ),
        ]),
      ),
    ),
  );
  if (lanjut != true) return false;
  try {
    await ph.Permission.locationWhenInUse.request();
    await ph.Permission.activityRecognition.request();
    await ph.Permission.notification.request();
    await ph.Permission.ignoreBatteryOptimizations.request();
  } catch (_) {}
  return true;
}

// ---------- HALAMAN IZIN ----------
class IzinPage extends StatefulWidget {
  const IzinPage({super.key});
  @override
  State<IzinPage> createState() => _IzinState();
}

class _IzinState extends State<IzinPage> with WidgetsBindingObserver {
  bool gps = false, bagi = false;
  LocationPermission? izin;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cek();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) cek();
  }

  Future<void> cek() async {
    // Dibungkus try agar error dari layanan lokasi atau penyimpanan
    // tidak menjadi exception yang tidak tertangani.
    try {
      final g = await Geolocator.isLocationServiceEnabled();
      final i = await Geolocator.checkPermission();
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        gps = g;
        izin = i;
        bagi = p.getBool('bagiLokasi') ?? false;
      });
    } catch (_) {}
  }

  Widget kartu(IconData i, Color warna, String judul, bool ok, String isi,
          VoidCallback aksi) =>
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
            color: warna.withAlpha(30),
            borderRadius: BorderRadius.circular(22)),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: CircleAvatar(
              backgroundColor: Colors.white, child: Icon(i, color: warna)),
          title: Text(judul,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(isi),
          trailing: Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded,
              color: ok ? const Color(0xFF22B573) : const Color(0xFFFF7A59)),
          onTap: aksi,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final boleh = izin == LocationPermission.always ||
        izin == LocationPermission.whileInUse;
    return Scaffold(
      appBar: AppBar(title: const Text('Izin lokasi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        kartu(Icons.gps_fixed_rounded, const Color(0xFF4F8CF6), 'GPS HP', gps,
            gps ? 'Nyala' : 'Mati, tekan untuk menyalakan', () async {
          await Geolocator.openLocationSettings();
        }),
        kartu(Icons.verified_user_rounded, ungu, 'Izin aplikasi', boleh,
            boleh ? 'Diizinkan, tekan untuk mengatur' : 'Tekan untuk izinkan',
            () async {
          if (izin == LocationPermission.denied) {
            await Geolocator.requestPermission();
          } else {
            await Geolocator.openAppSettings();
          }
          await cek();
        }),
        SwitchListTile(
          activeColor: ungu,
          title: const Text('Bagikan lokasiku',
              style: TextStyle(fontWeight: FontWeight.w800)),
          subtitle: const Text('Bisa dimatikan kapan saja'),
          value: bagi,
          onChanged: (v) async {
            final p = await SharedPreferences.getInstance();
            await p.setBool('bagiLokasi', v);
            if (mounted) setState(() => bagi = v);
          },
        ),
      ]),
    );
  }
}

// ---------- PANEL LAPISAN ----------
Future<void> panelLapisan(
  BuildContext context, {
  required bool satelit,
  required ValueChanged<bool> onSatelit,
  bool? kecepatan,
  ValueChanged<bool>? onKecepatan,
  bool? status,
  ValueChanged<bool>? onStatus,
  int? animasi,
  ValueChanged<int>? onAnimasi,
}) {
  var sat = satelit;
  var cepat = kecepatan;
  var stat = status;
  var anim = animasi;

  String contoh(String t) => t
      .replaceAll('{z}', '14')
      .replaceAll('{x}', '13091')
      .replaceAll('{y}', '8508')
      .replaceAll('{r}', '');

  Widget judul(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );

  Widget jenis(String nama, String gambar, bool pilih, VoidCallback aksi) =>
      Expanded(
        child: GestureDetector(
          onTap: aksi,
          child: Column(children: [
            Container(
              height: 86,
              width: double.infinity,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: pilih ? ungu : Colors.transparent, width: 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Image.network(gambar,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Container(color: const Color(0xFFE8F0FF))),
              ),
            ),
            const SizedBox(height: 6),
            Text(nama,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: pilih ? ungu : Colors.black87)),
          ]),
        ),
      );

  Widget ubin(Widget isi, String nama, Color warna, bool pilih,
          VoidCallback aksi) =>
      GestureDetector(
        onTap: aksi,
        child: Container(
          width: 88,
          height: 92,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            color: warna,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: pilih ? ungu : Colors.transparent, width: 2.5),
          ),
          child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 40, child: Center(child: isi)),
                const SizedBox(height: 6),
                Text(nama,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
        ),
      );

  Widget jejak(IconData i, Color c) => Stack(children: [
        const SizedBox(width: 56, height: 40),
        Positioned(left: 0, bottom: 2, child: Icon(i, size: 12, color: c)),
        Positioned(left: 10, top: 4, child: Icon(i, size: 16, color: c)),
        const Positioned(
          right: 0,
          top: 4,
          child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white,
              child: Icon(Icons.face_rounded, color: ungu)),
        ),
      ]);

  const nama = ['Mati', 'Salju', 'Gelembung', 'Sakura', 'Hati'];
  const ikon = [
    Icons.block_rounded,
    Icons.ac_unit_rounded,
    Icons.bubble_chart_rounded,
    Icons.local_florist_rounded,
    Icons.favorite_rounded,
  ];
  const warnaIkon = [
    Colors.grey,
    Color(0xFF4FB3F6),
    Color(0xFF35C5C0),
    Color(0xFFFF8FB1),
    Color(0xFFFF5C7A),
  ];
  const latar = [
    Color(0xFFF3F3F5),
    Color(0xFFE3F4FF),
    Color(0xFFE0F7F5),
    Color(0xFFFFEAF1),
    Color(0xFFFFE6EA),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(child: SizedBox()),
                  IconButton(
                      onPressed: () => Navigator.pop(c),
                      icon: const Icon(Icons.close_rounded)),
                ]),
                judul('Jenis peta'),
                Row(children: [
                  jenis('Default', contoh(petaBiasa), !sat, () {
                    set(() => sat = false);
                    onSatelit(false);
                  }),
                  const SizedBox(width: 12),
                  jenis('Satelit', contoh(petaSatelit), sat, () {
                    set(() => sat = true);
                    onSatelit(true);
                  }),
                ]),
                if (cepat != null) ...[
                  judul('Real-Time'),
                  Row(children: [
                    ubin(ikonKecepatan(36), 'Kecepatan',
                        const Color(0xFFE2F8EC), cepat == true, () {
                      set(() => cepat = !(cepat ?? false));
                      onKecepatan?.call(cepat!);
                    }),
                    ubin(
                        const Icon(Icons.emoji_emotions_rounded,
                            size: 34, color: Color(0xFFFFA726)),
                        'Status',
                        const Color(0xFFFFF2D9),
                        stat == true, () {
                      set(() => stat = !(stat ?? false));
                      onStatus?.call(stat!);
                    }),
                  ]),
                ],
                if (anim != null) ...[
                  judul('Animasi'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (var i = 0; i < nama.length; i++)
                        ubin(
                            i == 0
                                ? Icon(ikon[i], size: 32, color: warnaIkon[i])
                                : jejak(ikon[i], warnaIkon[i]),
                            nama[i],
                            latar[i],
                            anim == i, () {
                          set(() => anim = i);
                          onAnimasi?.call(i);
                        }),
                    ]),
                  ),
                ],
              ]),
        ),
      ),
    ),
  );
}

/// Latar hangat bergerak untuk tab-tab terang (Kita, Wishlist, Profil):
/// gradasi krem/peach/amber/rose pelan bergeser, menyatu dengan tema
/// vintage aplikasi. Dipakai di belakang konten tiap tab.
class LatarHangat extends StatefulWidget {
  const LatarHangat({super.key});

  @override
  State<LatarHangat> createState() => _LatarHangatState();
}

class _LatarHangatState extends State<LatarHangat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ger = AnimationController(
      vsync: this, duration: const Duration(seconds: 16))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _ger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ger,
      builder: (_, __) => CustomPaint(
        painter: _PelukisLatarHangat(_ger.value),
        size: Size.infinite,
      ),
    );
  }
}

class _PelukisLatarHangat extends CustomPainter {
  final double t;
  const _PelukisLatarHangat(this.t);

  @override
  void paint(Canvas c, Size s) {
    final full = Offset.zero & s;
    c.drawRect(full, Paint()..color = const Color(0xFFF6EFE3));
    void blob(Offset pusat, double r, Color warna) {
      c.drawCircle(
        pusat,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            warna,
            warna.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: pusat, radius: r)),
      );
    }

    final lebar = s.width;
    final tinggi = s.height;
    blob(Offset(lebar * (0.15 + 0.10 * t), tinggi * 0.12), lebar * 0.55,
        const Color(0xFFE8A07D).withValues(alpha: 0.20));
    blob(Offset(lebar * (0.90 - 0.08 * t), tinggi * (0.30 + 0.10 * t)),
        lebar * 0.5, const Color(0xFFD9A03F).withValues(alpha: 0.16));
    blob(Offset(lebar * (0.25 + 0.07 * t), tinggi * (0.85 - 0.06 * t)),
        lebar * 0.6, const Color(0xFFC1664B).withValues(alpha: 0.13));
    blob(Offset(lebar * 0.75, tinggi * 0.95), lebar * 0.45,
        const Color(0xFFEAD9C2).withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(covariant _PelukisLatarHangat old) => old.t != t;
}
