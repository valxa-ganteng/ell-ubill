import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:media_kit/media_kit.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'beranda.dart';
import 'lokasi.dart';
import 'main_game.dart';
import 'momen.dart';
import 'nonton.dart';
import 'profil.dart';
import 'wishlist.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    MediaKit.ensureInitialized();
  } catch (_) {}
  try {
    await Firebase.initializeApp();
  } catch (e) {
    // Kalau Firebase gagal, aplikasi tetap terbuka (tidak layar putih).
    debugPrint('Firebase gagal dimulai: $e');
  }
  runApp(MaterialApp(
    title: 'Ell & Ubill',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFC1664B),
        primary: const Color(0xFFB85C43),
        secondary: const Color(0xFF7A8450),
        surface: const Color(0xFFFFFBF0),
        onSurface: const Color(0xFF40302A),
        surfaceContainerHigh: const Color(0xFFFFFBF0),
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: const Color(0xFFF6EFE3),
      appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF6EFE3),
          foregroundColor: Color(0xFF40302A),
          scrolledUnderElevation: 0),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFFF6EFE3),
        indicatorColor: const Color(0xFFC1664B),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        height: 74,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFFA34E36)
                : const Color(0xFF8C6F5A))),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? const Color(0xFFFFFBF0)
                : const Color(0xFF8C6F5A))),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFFC1664B),
          foregroundColor: Color(0xFFFFFBF0)),
    ),
    home: const Gerbang(),
  ));
}

const abu = Color(0xFFF1E6D2);

/// Halaman masuk. Kalau sudah login Google, langsung ke aplikasi.
class Gerbang extends StatelessWidget {
  const Gerbang({super.key});

  Future<void> masuk(BuildContext context) async {
    final pesan = ScaffoldMessenger.of(context);
    Object? terakhir;
    for (var coba = 0; coba < 2; coba++) {
      try {
        await FirebaseAuth.instance
            .signInWithProvider(GoogleAuthProvider());
        return;
      } catch (e) {
        terakhir = e;
        final teks = e.toString();
        final bisaCobaLagi = teks.contains('encryption key') ||
            teks.contains('unknown') ||
            teks.contains('network') ||
            teks.contains('too-many-requests');
        if (!bisaCobaLagi || coba == 1) break;
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    try {
      final g = await GoogleSignIn().signIn();
      if (g == null) {
        pesan.showSnackBar(
            const SnackBar(content: Text('Masuk Google dibatalkan.')));
        return;
      }
      final auth = await g.authentication;
      await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(
            accessToken: auth.accessToken, idToken: auth.idToken),
      );
      return;
    } catch (e) {
      terakhir = e;
    }
    await masukTamu(context);
    debugPrint('Semua jalur masuk Google gagal: $terakhir');
  }

  Future<void> masukTamu(BuildContext context) async {
    final pesan = ScaffoldMessenger.of(context);
    try {
      await FirebaseAuth.instance.signInAnonymously();
      pesan.showSnackBar(
        const SnackBar(
          content: Text('Kamu masuk sebagai tamu dulu ya.'),
        ),
      );
      return;
    } catch (_) {}
    if (!context.mounted) return;
    pesan.showSnackBar(
      const SnackBar(
        content: Text(
            'Kamu masuk sebagai tamu di HP ini dulu ya — fitur online menyusul setelah masuk berhasil.'),
      ),
    );
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const Home()));
  }

  @override
  Widget build(BuildContext context) {
    // Kalau Firebase gagal dimulai, aplikasi tetap bisa dipakai.
    if (Firebase.apps.isEmpty) return const Home();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, s) {
        if (s.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (s.data != null) return const Home();
        return Scaffold(
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.favorite_rounded, size: 56),
              const SizedBox(height: 12),
              const Text('Ell & Ubill', style: TextStyle(fontSize: 24)),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => masuk(context),
                child: const Text('Masuk dengan Google'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => masukTamu(context),
                child: const Text('Lanjutkan sebagai tamu'),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Membaca string JSON menjadi Map. Kosong, null, rusak, atau bukan Map
/// menghasilkan Map kosong supaya aplikasi tidak crash.
Map<String, dynamic> bacaMap(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final v = jsonDecode(raw);
    return v is Map ? Map<String, dynamic>.from(v) : {};
  } catch (_) {
    return {};
  }
}

/// Membaca daftar tanggal penting. Hanya entri yang punya tanggal valid
/// yang dipakai, supaya tidak ada parse yang crash di halaman lain.
List<Map<String, dynamic>> bacaTanggal(String? raw) {
  if (raw == null || raw.isEmpty) return [];
  try {
    final v = jsonDecode(raw);
    if (v is! List) return [];
    return v
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => DateTime.tryParse((e['t'] ?? '').toString()) != null)
        .toList();
  } catch (_) {
    return [];
  }
}

Widget peta(String teks, [double? tinggi]) => Container(
      height: tinggi,
      width: double.infinity,
      decoration: BoxDecoration(color: abu, borderRadius: BorderRadius.circular(24)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.map_outlined, size: 40),
        const SizedBox(height: 8),
        Text(teks),
      ]),
    );

Widget tombol(IconData ikon, String teks, [VoidCallback? aksi]) => Expanded(
      child: Card(
        elevation: 0,
        color: abu,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aksi,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [
              Icon(ikon, size: 28),
              const SizedBox(height: 8),
              Text(teks),
            ]),
          ),
        ),
      ),
    );

int sisaHari(DateTime t) {
  final n = DateTime.now();
  final kini = DateTime.utc(n.year, n.month, n.day);
  var d = DateTime.utc(n.year, t.month, t.day);
  if (d.isBefore(kini)) d = DateTime.utc(n.year + 1, t.month, t.day);
  return d.difference(kini).inDays;
}

String teksSisa(int s) => s == 0 ? 'Hari ini' : '$s hari lagi';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  DateTime jadian = DateTime(2025, 12, 20);
  SharedPreferences? prefs;
  Map<String, dynamic> profil = {};
  Map<String, dynamic> momenData = {};
  List<Map<String, dynamic>> penting = [];
  int missu = 0;

  @override
  void initState() {
    super.initState();
    // Share dari TikTok/IG: pasang penerima + pindah ke tab Wishlist.
    pasangShareMasuk();
    shareMasuk.addListener(_saatShareMasuk);
    muat();
  }

  void _saatShareMasuk() {
    final v = shareMasuk.value;
    if (!mounted || v == null || v.isEmpty) return;
    if (tab != 2) setState(() => tab = 2);
  }

  @override
  void dispose() {
    shareMasuk.removeListener(_saatShareMasuk);
    super.dispose();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;

    // Parsing dilakukan sebelum setState supaya data rusak tidak
    // menghentikan setState di tengah jalan.
    final profilBaru = bacaMap(p.getString('profil'));
    final momenBaru = bacaMap(p.getString('momen'));
    final pentingBaru = bacaTanggal(p.getString('penting'));
    final jadianBaru = DateTime.tryParse(p.getString('jadian') ?? '') ?? jadian;

    setState(() {
      prefs = p;
      jadian = jadianBaru;
      profil = profilBaru;
      momenData = momenBaru;
      penting = pentingBaru;
      missu = p.getInt('missu') ?? 0;
    });
  }

  void ubah(VoidCallback f) {
    setState(f);
    prefs?.setString('jadian', jadian.toIso8601String());
  }

  Future<void> pilihTanggal() async {
    final now = DateTime.now();
    // initialDate harus berada di dalam rentang firstDate..lastDate,
    // kalau tidak showDatePicker akan assert/crash.
    var awal = jadian;
    if (awal.isBefore(DateTime(2000))) awal = DateTime(2000);
    if (awal.isAfter(now)) awal = now;

    final d = await showDatePicker(
        context: context, initialDate: awal, firstDate: DateTime(2000), lastDate: now);
    if (d != null) ubah(() => jadian = d);
  }

  Future<void> ke(Widget halaman) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => halaman));
    await muat();
  }

  void lokasi() => ke(const LokasiPage());
  void momen() => ke(const MomenPage());
  void main_() => ke(const PetPage());

  void kangen() {
    setState(() => missu++);
    prefs?.setInt('missu', missu);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Miss U ♥')));
  }

  String get mood {
    final s = momenData['status'];
    final w = s is Map ? DateTime.tryParse((s['w'] ?? '').toString()) : null;
    if (s is! Map || w == null || DateTime.now().difference(w).inHours >= 24) {
      return 'Mood kamu?';
    }
    return '${s['e']} ${s['t']}';
  }

  String get terdekat {
    final semua = <MapEntry<String, int>>[MapEntry('Anniversary', sisaHari(jadian))];
    for (final (id, awal) in [('a_', 'aku'), ('p_', 'pasangan')]) {
      final t = DateTime.tryParse((profil['${id}lahir'] ?? '').toString());
      final nama = (profil['${id}nama'] ?? '').toString();
      if (t != null) semua.add(MapEntry('Ultah ${nama.isEmpty ? awal : nama}', sisaHari(t)));
    }
    for (final p in penting) {
      final t = DateTime.tryParse((p['t'] ?? '').toString());
      if (t == null) continue;
      semua.add(MapEntry((p['n'] ?? 'Tanggal penting').toString(), sisaHari(t)));
    }
    semua.sort((a, b) => a.value.compareTo(b.value));
    return '${semua.first.key}: ${teksSisa(semua.first.value)}';
  }

  Widget kita() => BerandaPage(
        jadian: jadian,
        missu: missu,
        mood: mood,
        terdekat: terdekat,
        onTanggal: pilihTanggal,
        onKangen: kangen,
        onPenting: () => ke(const TanggalPage()),
        onLokasi: lokasi,
        onMomen: momen,
        onMain: main_,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        // Tab Kita, Nonton, dan Wishlist punya kepala sendiri (bebas status bar).
        appBar: tab == 3 ? AppBar(title: const Text('Ell & Ubill')) : null,
        body: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : [
                kita(),
                const NontonPage(),
                const WishlistPage(),
                const ProfilPage(),
              ][tab],
        // Naik di atas navigation bar ponsel (mode edge-to-edge).
        bottomNavigationBar: SafeArea(
          top: false,
          child: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            muat();
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.favorite_outline_rounded),
              selectedIcon: Icon(Icons.favorite_rounded),
              label: 'Kita',
            ),
            NavigationDestination(
              icon: Icon(Icons.movie_outlined),
              selectedIcon: Icon(Icons.movie_rounded),
              label: 'Nonton',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmark_border_rounded),
              selectedIcon: Icon(Icons.bookmark_rounded),
              label: 'Wishlist',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
          ),
        ),
      );
}

class TanggalPage extends StatefulWidget {
  const TanggalPage({super.key});
  @override
  State<TanggalPage> createState() => _TanggalState();
}

class _TanggalState extends State<TanggalPage> {
  List<Map<String, dynamic>> daftar = [];
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final daftarBaru = bacaTanggal(p.getString('penting'));
    setState(() {
      prefs = p;
      daftar = daftarBaru;
    });
  }

  void simpan() {
    prefs?.setString('penting', jsonEncode(daftar));
  }

  Future<void> tambah() async {
    var nama = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama tanggal'),
        content: TextField(autofocus: true, onChanged: (v) => nama = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Lanjut')),
        ],
      ),
    );
    if (ok != true || nama.trim().isEmpty || !mounted) return;
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d == null || !mounted) return;
    setState(() => daftar.add({'n': nama.trim(), 't': d.toIso8601String()}));
    simpan();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tanggal penting')),
        floatingActionButton: FloatingActionButton(onPressed: tambah, child: const Icon(Icons.add)),
        body: daftar.isEmpty
            ? const Center(child: Text('Tekan + untuk tambah tanggal'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final p in daftar)
                  Card(
                    elevation: 0,
                    color: abu,
                    child: ListTile(
                      leading: const Icon(Icons.event_outlined),
                      title: Text((p['n'] ?? '').toString()),
                      subtitle: Text(teksSisa(sisaHari(
                          DateTime.tryParse((p['t'] ?? '').toString()) ?? DateTime.now()))),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () {
                          setState(() => daftar.remove(p));
                          simpan();
                        },
                      ),
                    ),
                  ),
              ]),
      );
}
