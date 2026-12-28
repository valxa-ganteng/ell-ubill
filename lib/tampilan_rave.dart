import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderRepaintBoundary;
import 'package:path_provider/path_provider.dart';
import 'ikon_rave.dart';
import 'package:lottie/lottie.dart';

/// Halaman placeholder tampilan Rave — SEMUA isi di sini dummy
/// (tidak ada data asli, tidak ada jaringan). Tujuannya hanya
/// memperlihatkan susunan layar seperti layout APK Rave
/// (rave_activity_main, rearch_fragment_lobby,
/// rearch_fragment_rave, video_overlay, exo_player_view,
/// no_video_found) supaya bisa dibandingkan di HP.
///
/// Ukuran kunci disalin dari layout aslinya: avatar actionbar
/// 38dp, logo tengah 200x31dp, kolom cari radius 16dp, kartu
/// floating_play 208x117dp radius 15dp margin bawah 70dp,
/// seekbar tinggi 4dp padding 11dp, badge DM 16x16dp.
class TampilanRavePage extends StatefulWidget {
  const TampilanRavePage({super.key});

  @override
  State<TampilanRavePage> createState() => _TampilanRavePageState();
}

class _TampilanRavePageState extends State<TampilanRavePage> {
  final _scrollCtrl = ScrollController();
  final List<GlobalKey> _kunciBagian =
      List<GlobalKey>.generate(6, (_) => GlobalKey());
  bool _menyimpanSs = false;

  /// Screenshot otomatis semua bagian: halaman scroll sendiri
  /// dari bagian ke bagian, tiap bagian disimpan jadi PNG ke
  /// folder files aplikasi (terbuka lewat ZArchiver).
  Future<void> _screenshotSemua() async {
    if (_menyimpanSs) return;
    setState(() => _menyimpanSs = true);
    try {
      final base = await getExternalStorageDirectory();
      final folder = Directory('${base!.path}/tampilan_rave');
      await folder.create(recursive: true);
      var berhasil = 0;
      for (var i = 0; i < _kunciBagian.length; i++) {
        final ctx = _kunciBagian[i].currentContext;
        if (ctx == null) continue;
        final box = ctx.findRenderObject() as RenderBox;
        final target =
            RenderAbstractViewport.of(box).getOffsetToReveal(box, 0.0).offset;
        await _scrollCtrl.animateTo(
            target.clamp(0.0, _scrollCtrl.position.maxScrollExtent),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final boundary =
            ctx.findRenderObject() as RenderRepaintBoundary;
        final gambar = await boundary.toImage(pixelRatio: 2.0);
        final byteData =
            await gambar.toByteData(format: ui.ImageFormat.png);
        gambar.dispose();
        if (byteData == null) continue;
        final file = File('${folder.path}/bagian_${i + 1}.png');
        await file.writeAsBytes(byteData.buffer.asUint8List());
        berhasil++;
      }
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Screenshot otomatis selesai'),
            content: SelectableText(
                'Berhasil menyimpan $berhasil gambar ke:\n${folder.path}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal screenshot otomatis: $e')));
      }
    } finally {
      if (mounted) setState(() => _menyimpanSs = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B12),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Tampilan Rave (placeholder)',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700)),
      ),
      body: Stack(
        children: [
          // Latar gradasi mesh gaya shader Rave (placeholder).
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF232433),
                    Color(0xFF12121C),
                    Color(0xFF0B0B12),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -70,
            right: -60,
            child: _bolaLatar(const Color(0xFF3A4A8C)),
          ),
          Positioned(
            bottom: 120,
            left: -80,
            child: _bolaLatar(const Color(0xFF5A2E6E)),
          ),
          ListView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 40),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: FilledButton.icon(
                  onPressed: _menyimpanSs ? null : _screenshotSemua,
                  icon: _menyimpanSs
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              color: Colors.black87, strokeWidth: 2))
                      : const Icon(Icons.photo_camera_outlined),
                  label: Text(_menyimpanSs
                      ? 'Sedang menyimpan…'
                      : 'Screenshot otomatis semua bagian'),
                ),
              ),
              _judulBagian('1 · LAYAR UTAMA — LOBBY'),
              RepaintBoundary(key: _kunciBagian[0], child: _lobby()),
              _judulBagian('2 · RUANG NONTON'),
              RepaintBoundary(key: _kunciBagian[1], child: _ruang()),
              _judulBagian('3 · PEMUTAR VIDEO'),
              RepaintBoundary(key: _kunciBagian[2], child: _pemutar()),
              _judulBagian('4 · JELAJAH'),
              RepaintBoundary(key: _kunciBagian[3], child: _jelajah()),
              _judulBagian('5 · PANEL KOSONG'),
              RepaintBoundary(key: _kunciBagian[4], child: _kosong()),
              _judulBagian('6 · ANIMASI ASLI (video_ff)'),
              RepaintBoundary(key: _kunciBagian[5], child: _animasi()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bolaLatar(Color warna) => Container(
        width: 220,
        height: 220,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: warna.withValues(alpha: 0.35),
        ),
      );

  Widget _judulBagian(String teks) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
        child: Text(teks,
            style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2)),
      );

  // ---------------------------------------------------------------- lobby
  Widget _lobby() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Actionbar: avatar 38dp kiri, logo 200x31dp tengah,
        // ikon 36x34dp + badge 16dp kanan.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF39C2D7), Color(0xFF7A4FD0)],
                  ),
                ),
                child: const Icon(Icons.person,
                    color: Colors.white, size: 22),
              ),
              const Expanded(
                child: Center(
                  child: SizedBox(
                    width: 200,
                    height: 31,
                    child: Center(
                      child: Text('rave',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                              letterSpacing: -1)),
                    ),
                  ),
                ),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  const SizedBox(
                    width: 36,
                    height: 34,
                    child: Icon(Icons.mail_outline,
                        color: Colors.white, size: 24),
                  ),
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE5484D),
                        shape: BoxShape.circle,
                      ),
                      child: const Text('3',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Kolom cari: radius 16dp, margin 12dp horizontal.
        Container(
          height: 52,
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: const Row(
            children: [
              IkonRave('ic_search_white_lobby', ukuran: 22),
              SizedBox(width: 10),
              Text('Cari',
                  style: TextStyle(color: Colors.white38, fontSize: 18)),
            ],
          ),
        ),
        // Strip orang-orang (avatar placeholder).
        SizedBox(
          height: 84,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              for (var i = 0; i < 7; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF3A4A8C),
                              Color(0xFF5A2E6E),
                            ],
                          ),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: const Icon(Icons.person,
                            color: Colors.white70, size: 26),
                      ),
                      const SizedBox(height: 4),
                      Text('Orang ${i + 1}',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 10)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Lounge: Radio / TV / Musik.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _kartuLounge(
                  const IkonRave('ic_voice_studio_radio',
                      ukuran: 28),
                  'Radio',
                  const Color(0xFF7A4FD0)),
              const SizedBox(width: 10),
              _kartuLounge(const Icon(Icons.tv, color: Colors.white, size: 28),
                  'TV', const Color(0xFF39C2D7)),
              const SizedBox(width: 10),
              _kartuLounge(
                  const Icon(Icons.music_note,
                      color: Colors.white, size: 28),
                  'Musik',
                  const Color(0xFFE5484D)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Text('Publik',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
        ),
        // Daftar ruang: thumbnail kotak placeholder.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1,
            ),
            itemCount: 4,
            itemBuilder: (_, i) => Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: i.isEven
                      ? const [Color(0xFF2B2D44), Color(0xFF3A4A8C)]
                      : const [Color(0xFF33243E), Color(0xFF5A2E6E)],
                ),
              ),
              child: Stack(
                children: [
                  const Center(
                    child: Icon(Icons.play_circle_fill,
                        color: Colors.white54, size: 44),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Text('Ruang contoh ${i + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                  const Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      children: [
                        IkonRave('ic_eye', ukuran: 14),
                        SizedBox(width: 4),
                        Text('128',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kartuLounge(Widget anak, String label, Color warna) {
    return Expanded(
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [warna, warna.withValues(alpha: 0.55)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            anak,
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- ruang
  Widget _ruang() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 430,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Area video placeholder + tombol putar tengah
                  // (alpha 0.75, elevation 8dp di layout Rave).
                  const Center(
                    child: Icon(Icons.play_circle_fill,
                        color: Colors.white70, size: 64),
                  ),
                  // Kembali (kiri atas).
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _pillBulatan(
                        const IkonRave('ic_back_arrow', ukuran: 20),
                        'Kembali (placeholder)'),
                  ),
                  // Badge LIVE (kanan atas).
                  Positioned(
                    top: 10,
                    right: 54,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                              radius: 4, backgroundColor: Color(0xFFE5484D)),
                          SizedBox(width: 6),
                          Text('LIVE',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  // Cast + setelan (kanan atas).
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      children: [
                        _pillBulatan(
                            const IkonRave('ic_cast_connected',
                                ukuran: 20),
                            'Cast (placeholder)'),
                        const SizedBox(width: 8),
                        _pillBulatan(
                            const IkonRave('ic_mesh_settings', ukuran: 20),
                            'Setelan (placeholder)'),
                      ],
                    ),
                  ),
                  // Kartu floating_play: 208x117dp, radius 15dp,
                  // margin bawah 70dp.
                  Positioned(
                    right: 12,
                    bottom: 70,
                    child: Container(
                      width: 208,
                      height: 117,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 4,
                              offset: const Offset(0, 2)),
                        ],
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2B2D44), Color(0xFF3A4A8C)],
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: const Stack(
                          fit: StackFit.expand,
                          children: [
                            Center(
                              child: Icon(Icons.movie_outlined,
                                  color: Colors.white38, size: 40),
                            ),
                            Center(
                              child: IkonRave('ic_play_static',
                                  ukuran: 40, warna: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Bawah: pill aksi, judul, seekbar 4dp, waktu.
                  Positioned(
                    left: 11,
                    right: 11,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _pillAksi(
                                const IkonRave('ic_live_chat',
                                    ukuran: 18),
                                'Obrolan'),
                            const SizedBox(width: 10),
                            _pillAksi(
                                const IkonRave('ic_live_mic_on',
                                    ukuran: 18),
                                'Mic'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const SizedBox(
                          width: 200,
                          child: Text('Judul video contoh',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 2),
                        const Row(
                          children: [
                            Icon(Icons.person,
                                color: Colors.white70, size: 14),
                            SizedBox(width: 4),
                            Text('Channel contoh',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Seekbar: track 4dp, padding 11dp.
                        LayoutBuilder(
                          builder: (_, cons) => Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color:
                                      Colors.white.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Container(
                                height: 4,
                                width: cons.maxWidth * 0.35,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Positioned(
                                left: cons.maxWidth * 0.35 - 5,
                                top: -3.5,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('01:23',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12)),
                            Text('03:45',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Bar obrolan placeholder (Mic + Chat seperti panel Rave).
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xFF262626),
                  child: IkonRave('ic_live_mic_on', ukuran: 18),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Kirim pesan… (placeholder)',
                      style:
                          TextStyle(color: Colors.white38, fontSize: 14)),
                ),
                IkonRave('ic_send', ukuran: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillBulatan(Widget anak, String label) {
    return Tooltip(
      message: label,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child: anak,
      ),
    );
  }

  Widget _pillAksi(Widget anak, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          anak,
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- pemutar
  Widget _pemutar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Center(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                      color: Colors.white70, strokeWidth: 3),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('Subtitle contoh',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- jelajah
  Widget _jelajah() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text('Jelajahi YouTube',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
              ),
              IkonRave('ic_search_white_lobby', ukuran: 24),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < 2; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        colors: i.isEven
                            ? const [Color(0xFF2B2D44), Color(0xFF3A4A8C)]
                            : const [Color(0xFF33243E), Color(0xFF5A2E6E)],
                      ),
                    ),
                    child: const Center(
                      child: Icon(Icons.play_circle_fill,
                          color: Colors.white54, size: 52),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Video jelajah contoh ${i + 1}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
                const Text('Channel contoh · 12 rb ditonton',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
        // Rak Shorts potret.
        SizedBox(
          height: 190,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (var i = 0; i < 5; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Container(
                    width: 104,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF3A4A8C),
                          Color(0xFF232433),
                        ],
                      ),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(Icons.bolt, color: Colors.white70, size: 26),
                        SizedBox(height: 6),
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Text('Shorts contoh',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white, fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Bottom nav placeholder: ikon garis + lingkaran tengah.
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
            border:
                Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Icon(Icons.home_outlined, color: Colors.white, size: 24),
              Icon(Icons.bolt_outlined, color: Colors.white54, size: 24),
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: Icon(Icons.add, color: Colors.black, size: 22),
              ),
              Icon(Icons.subscriptions_outlined,
                  color: Colors.white54, size: 24),
              Icon(Icons.person_outline, color: Colors.white54, size: 24),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------- animasi
  Widget _animasi() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Column(
          children: [
            const Text(
                'Panah fast-forward pemutar Rave — berputar terus sebagai contoh (assets/anim/video_ff.json)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            Lottie.asset('assets/anim/video_ff.json',
                width: 220, height: 88, repeat: true, animate: true),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- kosong
  Widget _kosong() {
    return SizedBox(
      height: 200,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IkonRave('ic_no_videos_found', ukuran: 120),
            const SizedBox(height: 20),
            const Text('Tidak ada video (placeholder)',
                style: TextStyle(color: Colors.white54, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
