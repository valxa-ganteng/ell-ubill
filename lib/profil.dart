import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ikon.dart';
import 'lapisan.dart' hide ungu;

/// Membaca string JSON menjadi Map. Kalau kosong, null, rusak, atau bukan Map,
/// hasilnya Map kosong supaya aplikasi tidak crash.
Map<String, dynamic> _decodeMap(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final v = jsonDecode(raw);
    return v is Map ? Map<String, dynamic>.from(v) : {};
  } catch (_) {
    return {};
  }
}

/// Membaca string JSON menjadi List of Map. Elemen yang bukan Map dilewati.
/// Kalau kosong, null, rusak, atau bukan List, hasilnya list kosong.
List<Map<String, dynamic>> _decodeListMap(String? raw) {
  if (raw == null || raw.isEmpty) return [];
  try {
    final v = jsonDecode(raw);
    if (v is! List) return [];
    return v
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  } catch (_) {
    return [];
  }
}

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  SharedPreferences? prefs;
  DateTime jadian = DateTime(2025, 12, 20);
  Map<String, dynamic> profil = {};
  List<Map<String, dynamic>> penting = [];
  int missu = 0;
  int petXp = 0;
  int ceritaCount = 0;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;

    // Semua parsing dilakukan sebelum setState, supaya data rusak tidak
    // membuat setState berhenti di tengah jalan.
    final momen = _decodeMap(p.getString('momen'));
    final daftar = momen['daftar'];
    final jumlahCerita = daftar is List ? daftar.length : 0;

    final jadianBaru =
        DateTime.tryParse(p.getString('jadian') ?? '') ?? jadian;
    final profilBaru = _decodeMap(p.getString('profil'));
    final pentingBaru = _decodeListMap(p.getString('penting'));

    setState(() {
      prefs = p;
      jadian = jadianBaru;
      profil = profilBaru;
      penting = pentingBaru;
      missu = p.getInt('missu') ?? 0;
      petXp = p.getInt('pet_xp') ?? 0;
      ceritaCount = jumlahCerita;
    });
  }

  Future<void> _simpanProfil() async {
    await prefs?.setString('profil', jsonEncode(profil));
  }

  int get _hariBersama {
    final now = DateTime.now();
    final a = DateTime(jadian.year, jadian.month, jadian.day);
    final b = DateTime(now.year, now.month, now.day);
    final diff = b.difference(a).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get _keintiman => (missu * 2) + (petXp ~/ 10) + (ceritaCount * 5) + (_hariBersama ~/ 3);

  String _nama(String prefix, String fallback) {
    final n = (profil['${prefix}nama'] ?? '').toString().trim();
    return n.isEmpty ? fallback : n;
  }

  String _formatTanggal(DateTime d) {
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${d.day} ${bulan[d.month - 1]}${d.year}';
  }

  Future<void> _editOrang(String prefix, String label) async {
    final namaCtrl = TextEditingController(text: (profil['${prefix}nama'] ?? '').toString());
    DateTime? lahir = DateTime.tryParse((profil['${prefix}lahir'] ?? '').toString());

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(c).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit Profil $label',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: hitam),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: namaCtrl,
                decoration: InputDecoration(
                  labelText: 'Nama panggilan',
                  filled: true,
                  fillColor: const Color(0xFFF6F6F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final pilih = await showDatePicker(
                    context: c,
                    initialDate: lahir ?? DateTime(2005, 1, 1),
                    firstDate: DateTime(1960),
                    lastDate: DateTime.now(),
                  );
                  if (pilih != null) {
                    setModal(() => lahir = pilih);
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F6F6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cake_outlined, color: ungu, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        lahir == null ? 'Pilih tanggal lahir' : _formatTanggal(lahir!),
                        style: const TextStyle(fontSize: 15, color: hitam),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ungu,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    setState(() {
                      profil['${prefix}nama'] = namaCtrl.text.trim();
                      if (lahir != null) {
                        profil['${prefix}lahir'] = lahir!.toIso8601String();
                      }
                    });
                    _simpanProfil();
                    Navigator.pop(c);
                  },
                  child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _bukaFaq() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('FAQ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: hitam)),
            SizedBox(height: 14),
            Text('• Apakah data sudah tersambung ke 2 HP?', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Saat ini data masih tersimpan lokal di HP ini sebelum fitur sambung 2 HP diaktifkan.',
                style: TextStyle(color: Colors.black54)),
            SizedBox(height: 12),
            Text('• Bagaimana cara mengatur ulang tahun?', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Ketuk lingkaran foto/nama di bagian atas untuk mengisi nama panggilan dan tanggal lahir.',
                style: TextStyle(color: Colors.black54)),
            SizedBox(height: 12),
            Text('• Kenapa lokasi perlu izin?', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Buka tombol Otorisasi untuk memastikan izin lokasi aktif agar peta berjalan normal.',
                style: TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _avatarCard(String prefix, String fallback, Color ring) {
    final nama = _nama(prefix, fallback);
    final lahir = DateTime.tryParse((profil['${prefix}lahir'] ?? '').toString());
    return Expanded(
      child: InkWell(
        onTap: () => _editOrang(prefix, fallback),
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ring, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: ring.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 36,
                backgroundColor: ring.withValues(alpha: 0.14),
                child: Text(
                  nama.characters.first.toUpperCase(),
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: ring),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              nama,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: hitam),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              lahir == null ? 'Ketuk isi ultah' : _formatTanggal(lahir),
              style: const TextStyle(fontSize: 12, color: Colors.black45),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile({
    required IconData ikon,
    required Color warna,
    required String judul,
    required String nilai,
    required String sub,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECECF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(ikon, size: 18, color: warna),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  judul,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            nilai,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: hitam),
          ),
          Text(
            sub,
            style: const TextStyle(fontSize: 11, color: Colors.black45),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timeline = <Map<String, dynamic>>[
      {'judul': 'Mulai bersama', 'tanggal': jadian, 'ikon': Icons.favorite_rounded, 'warna': const Color(0xFFFF6FB0)},
      ...penting.map((e) => <String, dynamic>{
            'judul': (e['n'] ?? 'Tanggal penting').toString(),
            'tanggal': DateTime.tryParse((e['t'] ?? '').toString()) ?? DateTime.now(),
            'ikon': Icons.event_rounded,
            'warna': ungu,
          }),
    ]..sort((a, b) => (b['tanggal'] as DateTime).compareTo(a['tanggal'] as DateTime));

    return RefreshIndicator(
      onRefresh: _muat,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF3EEFF), Color(0xFFFFF0F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _avatarCard('a_', 'Ell', ungu),
                    Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)],
                          ),
                          child: const Icon(Icons.favorite_rounded, color: Color(0xFFFF6FB0), size: 22),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$_hariBersama hari',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: hitam),
                        ),
                      ],
                    ),
                    _avatarCard('p_', 'Ubill', const Color(0xFFFF6FB0)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _statTile(
                ikon: Icons.favorite_rounded,
                warna: const Color(0xFFFF6FB0),
                judul: 'Bersama selama',
                nilai: '$_hariBersama hari',
                sub: 'Sejak ${_formatTanggal(jadian)}',
              ),
              _statTile(
                ikon: Icons.auto_stories_rounded,
                warna: const Color(0xFF6FC3FF),
                judul: 'Kisah cinta kalian',
                nilai: '$ceritaCount',
                sub: 'Momen tersimpan',
              ),
              _statTile(
                ikon: Icons.pets_rounded,
                warna: const Color(0xFFFFB74D),
                judul: 'Pet',
                nilai: 'Lv.${(petXp ~/ 100) + 1}',
                sub: 'Mochi • $petXp XP',
              ),
              _statTile(
                ikon: Icons.volunteer_activism_rounded,
                warna: ungu,
                judul: 'MissU',
                nilai: '$missu',
                sub: 'Total ketuk kangen',
              ),
              _statTile(
                ikon: Icons.local_fire_department_rounded,
                warna: const Color(0xFFFF7A6B),
                judul: 'Keintiman',
                nilai: '$_keintiman',
                sub: 'Poin kedekatan',
              ),
              _statTile(
                ikon: Icons.bolt_rounded,
                warna: const Color(0xFF56C596),
                judul: 'Streak Cinta',
                nilai: '${_hariBersama > 0 ? 1 : 0} hari',
                sub: 'Tetap aktif tiap hari',
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const IzinPage()),
                  ),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F7FA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.verified_user_outlined, color: ungu, size: 20),
                        SizedBox(width: 8),
                        Text('Otorisasi', style: TextStyle(fontWeight: FontWeight.w700, color: hitam)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: _bukaFaq,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F7FA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.help_outline_rounded, color: hitam, size: 20),
                        SizedBox(width: 8),
                        Text('FAQ', style: TextStyle(fontWeight: FontWeight.w700, color: hitam)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          const Text(
            'Garis waktu',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: hitam),
          ),
          const SizedBox(height: 10),
          for (final item in timeline)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F7FA),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (item['warna'] as Color).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item['ikon'] as IconData, color: item['warna'] as Color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['judul'] as String,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: hitam),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatTanggal(item['tanggal'] as DateTime),
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
