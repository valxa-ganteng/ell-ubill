import 'package:flutter/material.dart';

const ungu = Color(0xFF8B6CF6);
const petaBiasa =
    'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png';
const petaSatelit =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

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
            border:
                Border.all(color: pilih ? ungu : Colors.transparent, width: 2.5),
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
                  jenis(
                      'Default',
                      'https://a.basemaps.cartocdn.com/rastertiles/voyager/14/13091/8508.png',
                      !sat, () {
                    set(() => sat = false);
                    onSatelit(false);
                  }),
                  const SizedBox(width: 12),
                  jenis(
                      'Satelit',
                      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/14/8508/13091',
                      sat, () {
                    set(() => sat = true);
                    onSatelit(true);
                  }),
                ]),
                if (cepat != null) ...[
                  judul('Real-Time'),
                  Row(children: [
                    ubin(
                        const Icon(Icons.speed_rounded,
                            size: 34, color: Color(0xFF22B573)),
                        'Kecepatan',
                        const Color(0xFFE2F8EC),
                        cepat == true, () {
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
