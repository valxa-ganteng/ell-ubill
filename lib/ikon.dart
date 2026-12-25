import 'dart:math';
import 'package:flutter/material.dart';

const hitam = Color(0xFF222222);
const ungu = Color(0xFF9B7BFF);

class IkonLokasi extends StatelessWidget {
  const IkonLokasi({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 48,
        height: 46,
        child: Stack(alignment: Alignment.center, children: [
          Positioned(bottom: 0, child: Icon(Icons.map_rounded, size: 44, color: Color(0xFF7FD6A8))),
          Positioned(top: 0, child: Icon(Icons.location_on_rounded, size: 34, color: Color(0xFFFF7A6B))),
          Positioned(top: 6, child: Icon(Icons.favorite_rounded, size: 13, color: Colors.white)),
        ]),
      );
}

class IkonMomen extends StatelessWidget {
  const IkonMomen({super.key});

  Widget foto(Color warna, [Widget? isi]) => Container(
        width: 34,
        height: 36,
        decoration: BoxDecoration(
          color: warna,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Colors.white, width: 2.5),
        ),
        child: isi,
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 48,
        height: 46,
        child: Stack(alignment: Alignment.center, children: [
          Positioned(top: 2, right: 3, child: Transform.rotate(angle: 0.2, child: foto(ungu))),
          Positioned(
            bottom: 1,
            left: 5,
            child: foto(const Color(0xFF6FC3FF),
                const Icon(Icons.sentiment_very_satisfied_rounded, size: 22, color: Colors.white)),
          ),
          const Positioned(
              top: 0, left: 0, child: Icon(Icons.favorite_rounded, size: 18, color: Color(0xFFFF6FB0))),
        ]),
      );
}

class IkonMain extends StatelessWidget {
  const IkonMain({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 48,
        height: 46,
        child: Center(
            child: Icon(Icons.sports_esports_rounded, size: 46, color: Color(0xFFFF6FB0))),
      );
}

class IkonPet extends StatelessWidget {
  const IkonPet({super.key});
  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: -0.05,
        child: Container(
          width: 62,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFFFD98A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: double.infinity,
              color: const Color(0xFF8CC8F5),
              alignment: Alignment.center,
              child: const Text('🐱', style: TextStyle(fontSize: 32)),
            ),
            const Text('MOCHI', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
          ]),
        ),
      );
}

enum Bentuk { setelan, posisi, lapisan }

class IkonPeta extends StatelessWidget {
  final Bentuk bentuk;
  const IkonPeta(this.bentuk, {super.key});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(24, 24), painter: _Lukis(bentuk));
}

class _Lukis extends CustomPainter {
  final Bentuk bentuk;
  _Lukis(this.bentuk);

  @override
  void paint(Canvas c, Size s) {
    Paint garis(Color w) => Paint()
      ..color = w
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final titik = Paint()..color = ungu;
    const tengah = Offset(12, 12);

    switch (bentuk) {
      case Bentuk.setelan:
        final p = Path()..moveTo(23, 12);
        for (var i = 1; i < 6; i++) {
          p.lineTo(12 + 11 * cos(i * pi / 3), 12 + 11 * sin(i * pi / 3));
        }
        c.drawPath(p..close(), garis(hitam));
        c.drawCircle(tengah, 3.5, titik);
      case Bentuk.posisi:
        c.drawCircle(tengah, 8, garis(hitam));
        for (var i = 0; i < 4; i++) {
          final a = Offset(cos(i * pi / 2), sin(i * pi / 2));
          c.drawLine(tengah + a * 8, tengah + a * 11.5, garis(hitam));
        }
        c.drawCircle(tengah, 3.2, titik);
      case Bentuk.lapisan:
        c.drawPath(
            Path()
              ..moveTo(12, 3)
              ..lineTo(22, 9)
              ..lineTo(12, 15)
              ..lineTo(2, 9)
              ..close(),
            garis(hitam));
        c.drawPath(
            Path()
              ..moveTo(3, 15)
              ..lineTo(12, 20.5)
              ..lineTo(21, 15),
            garis(ungu));
    }
  }

  @override
  bool shouldRepaint(_Lukis lama) => lama.bentuk != bentuk;
}
