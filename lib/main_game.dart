import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ikon.dart';

class PetPage extends StatefulWidget {
  const PetPage({super.key});

  @override
  State<PetPage> createState() => _PetPageState();
}

class _PetPageState extends State<PetPage> with TickerProviderStateMixin {
  SharedPreferences? prefs;
  int kenyang = 80;
  int senang = 85;
  int energi = 75;
  int xp = 0;

  late final AnimationController _napasCtrl;
  late final AnimationController _loncatCtrl;
  String _pesan = 'Mochi senang lihat kalian berdua!';
  int _indexTopik = 0;

  final List<String> _topikHarian = const [
    'Siapa yang lebih mungkin ketiduran duluan saat video call?',
    'Siapa yang lebih sering bilang "terserah" pas milih makan?',
    'Siapa yang lebih cepat kangen kalau seharian nggak chat?',
    'Siapa yang lebih jago bikin suasana jadi cair lagi?',
    'Siapa yang lebih sering ngajak jalan mendadak?',
  ];

  final List<String> _deepTalk = const [
    'Hal kecil apa dariku yang paling bikin kamu merasa dihargai?',
    'Kenangan mana dari kita yang paling sering tiba-tiba kamu ingat?',
    'Apa satu hal yang ingin kita lakukan bareng dalam 3 bulan ke depan?',
    'Kalau lagi capek banget, kamu lebih suka didengerin atau ditemenin diam?',
  ];

  @override
  void initState() {
    super.initState();
    _napasCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _loncatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _muat();
  }

  @override
  void dispose() {
    _napasCtrl.dispose();
    _loncatCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = p;
      kenyang = p.getInt('pet_kenyang') ?? 80;
      senang = p.getInt('pet_senang') ?? 85;
      energi = p.getInt('pet_energi') ?? 75;
      xp = p.getInt('pet_xp') ?? 0;
    });
  }

  Future<void> _simpan() async {
    await prefs?.setInt('pet_kenyang', kenyang);
    await prefs?.setInt('pet_senang', senang);
    await prefs?.setInt('pet_energi', energi);
    await prefs?.setInt('pet_xp', xp);
  }

  void _aksi(String jenis) {
    _loncatCtrl.forward(from: 0);
    setState(() {
      if (jenis == 'makan') {
        kenyang = min(100, kenyang + 18);
        energi = min(100, energi + 5);
        xp += 10;
        _pesan = 'Nyam! Mochi kenyang dan makin aktif.';
      } else if (jenis == 'elus') {
        senang = min(100, senang + 16);
        xp += 8;
        _pesan = 'Mochi suka banget dielus! (+8 XP)';
      } else if (jenis == 'main') {
        if (energi < 10) {
          _pesan = 'Mochi agak lelah, kasih makan atau istirahat dulu ya.';
          return;
        }
        energi = max(0, energi - 12);
        senang = min(100, senang + 20);
        kenyang = max(0, kenyang - 8);
        xp += 15;
        _pesan = 'Seru banget main bareng! (+15 XP)';
      }
    });
    _simpan();
  }

  void _bukaKartuTeks(String judul, List<String> daftar, Color warna) {
    int idx = Random().nextInt(daftar.length);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: warna)),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  daftar[idx],
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: hitam, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: warna,
                        side: BorderSide(color: warna),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => setModal(() => idx = (idx + 1) % daftar.length),
                      child: const Text('Acak lagi', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: warna,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barStatus(String label, int nilai, Color warna, IconData ikon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(ikon, size: 14, color: warna),
                const SizedBox(width: 4),
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hitam)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: nilai / 100,
                minHeight: 7,
                backgroundColor: warna.withValues(alpha: 0.18),
                color: warna,
              ),
            ),
            const SizedBox(height: 4),
            Text('$nilai%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _tombolAksi(String label, IconData ikon, Color warna, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: warna.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: warna.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Icon(ikon, color: warna, size: 24),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: warna)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = (xp ~/ 100) + 1;
    final xpDalamLevel = xp % 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Main & Pet')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Area Peliharaan Mochi
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEEF6FF), Color(0xFFF6EEFF)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'MOCHI • Lv.$level',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: ungu),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: xpDalamLevel / 100,
                          minHeight: 8,
                          backgroundColor: Colors.white,
                          color: ungu,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('$xpDalamLevel/100', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 22),
                GestureDetector(
                  onTap: () => _aksi('elus'),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_napasCtrl, _loncatCtrl]),
                    builder: (_, child) {
                      final napas = sin(_napasCtrl.value * pi) * 0.04;
                      final loncat = -sin(_loncatCtrl.value * pi) * 22;
                      return Transform.translate(
                        offset: Offset(0, loncat),
                        child: Transform.scale(
                          scale: 1.0 + napas,
                          child: child,
                        ),
                      );
                    },
                    child: Container(
                      width: 128,
                      height: 128,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD98A),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 16, offset: Offset(0, 8)),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text('🐱', style: TextStyle(fontSize: 64)),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _pesan,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: hitam),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _barStatus('Kenyang', kenyang, const Color(0xFFFF9800), Icons.restaurant_rounded),
                    const SizedBox(width: 8),
                    _barStatus('Senang', senang, const Color(0xFFFF6FB0), Icons.favorite_rounded),
                    const SizedBox(width: 8),
                    _barStatus('Energi', energi, const Color(0xFF56C596), Icons.bolt_rounded),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _tombolAksi('Makan', Icons.lunch_dining_rounded, const Color(0xFFFF9800), () => _aksi('makan')),
                    const SizedBox(width: 10),
                    _tombolAksi('Elus', Icons.pets_rounded, const Color(0xFFFF6FB0), () => _aksi('elus')),
                    const SizedBox(width: 10),
                    _tombolAksi('Main', Icons.sports_esports_rounded, ungu, () => _aksi('main')),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Topik Harian ala Love8
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F7FA),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFECECF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.forum_rounded, color: ungu, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Topik Harian',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: hitam),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _indexTopik = (_indexTopik + 1) % _topikHarian.length),
                      child: const Text('Ganti'),
                    ),
                  ],
                ),
                Text(
                  _topikHarian[_indexTopik],
                  style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Kartu Game & Aktivitas
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _bukaKartuTeks('Deep Talk', _deepTalk, ungu),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EEFF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: ungu, size: 28),
                        SizedBox(height: 10),
                        Text('Deep Talk', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: hitam)),
                        SizedBox(height: 2),
                        Text('Kartu obrolan berdua', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(content: Text('Sentuhan cinta terkirim!')));
                    _aksi('elus');
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0F6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.touch_app_rounded, color: Color(0xFFFF6FB0), size: 28),
                        SizedBox(height: 10),
                        Text('Love Touch', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: hitam)),
                        SizedBox(height: 2),
                        Text('Kirim peluk virtual', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
