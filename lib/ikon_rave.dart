import 'package:flutter/material.dart';

/// Ikon vektor asli Rave (res/drawable APK) yang diubah dari
/// pathData XML-nya menjadi lukisan Flutter. Warna mengikuti
/// fillColor asli; bila warna berupa referensi tema, painter
/// memakai warna widget `warna`.
class IkonRave extends StatelessWidget {
  final String nama;
  final double ukuran;
  final Color warna;
  const IkonRave(this.nama, {super.key, this.ukuran = 24, this.warna = Colors.white});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: ukuran,
      height: ukuran,
      child: CustomPaint(painter: _IkonRavePainter(nama, warna)),
    );
  }
}

const _dimensi = <String, Size>{
  'ic_search_white_lobby': Size(24, 24),
  'ic_back_arrow': Size(960, 960),
  'ic_cast_connected': Size(24, 24),
  'ic_mesh_settings': Size(100, 99.74),
  'ic_live_mic_on': Size(24, 24),
  'ic_live_chat': Size(100, 100),
  'ic_send': Size(24, 24),
  'ic_play_static': Size(22, 22),
  'ic_eye': Size(1200, 1200),
  'ic_no_videos_found': Size(1000, 878.2),
  'ic_voice_studio_radio': Size(24, 24)

};

class _IkonRavePainter extends CustomPainter {
  final String nama;
  final Color warnaDasar;
  const _IkonRavePainter(this.nama, this.warnaDasar);

  @override
  void paint(Canvas c, Size size) {
    final dim = _dimensi[nama] ?? const Size(24, 24);
    c.save();
    c.scale(size.width / dim.width, size.height / dim.height);
    final p = Paint()..color = warnaDasar;
    switch (nama) {
    case 'ic_search_white_lobby':
      final q1 = Path()
        ..moveTo(15.5, 14)
        ..lineTo(14.71, 14)
        ..lineTo(14.43, 13.73)
        ..cubicTo(15.41, 12.59, 16, 11.11, 16, 9.5)
        ..cubicTo(16, 5.91, 13.09, 3, 9.5, 3)
        ..cubicTo(5.91, 3, 3, 5.91, 3, 9.5)
        ..cubicTo(3, 13.09, 5.91, 16, 9.5, 16)
        ..cubicTo(11.11, 16, 12.59, 15.41, 13.73, 14.43)
        ..lineTo(14, 14.71)
        ..lineTo(14, 15.5)
        ..lineTo(19, 20.49)
        ..lineTo(20.49, 19)
        ..lineTo(15.5, 14)
        ..close()
        ..moveTo(9.5, 14)
        ..cubicTo(7.01, 14, 5, 11.99, 5, 9.5)
        ..cubicTo(5, 7.01, 7.01, 5, 9.5, 5)
        ..cubicTo(11.99, 5, 14, 7.01, 14, 9.5)
        ..cubicTo(14, 11.99, 11.99, 14, 9.5, 14)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_back_arrow':
      final q1 = Path()
        ..moveTo(313, 520)
        ..lineTo(537, 744)
        ..lineTo(480, 800)
        ..lineTo(160, 480)
        ..lineTo(480, 160)
        ..lineTo(537, 216)
        ..lineTo(313, 440)
        ..lineTo(800, 440)
        ..lineTo(800, 520)
        ..lineTo(313, 520)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_cast_connected':
      final q1 = Path()
        ..moveTo(1, 18)
        ..lineTo(1, 21)
        ..lineTo(4, 21)
        ..cubicTo(4, 19.34, 2.66, 18, 1, 18)
        ..close()
        ..moveTo(1, 14)
        ..lineTo(1, 16)
        ..cubicTo(3.76, 16, 6, 18.24, 6, 21)
        ..lineTo(8, 21)
        ..cubicTo(8, 17.13, 4.87, 14, 1, 14)
        ..close()
        ..moveTo(19, 7)
        ..lineTo(5, 7)
        ..lineTo(5, 8.63)
        ..cubicTo(8.96, 9.91, 12.09, 13.04, 13.37, 17)
        ..lineTo(19, 17)
        ..lineTo(19, 7)
        ..close()
        ..moveTo(1, 10)
        ..lineTo(1, 12)
        ..cubicTo(5.97, 12, 10, 16.03, 10, 21)
        ..lineTo(12, 21)
        ..cubicTo(12, 14.92, 7.07, 10, 1, 10)
        ..close()
        ..moveTo(21, 3)
        ..lineTo(3, 3)
        ..cubicTo(1.9, 3, 1, 3.9, 1, 5)
        ..lineTo(1, 8)
        ..lineTo(3, 8)
        ..lineTo(3, 5)
        ..lineTo(21, 5)
        ..lineTo(21, 19)
        ..lineTo(14, 19)
        ..lineTo(14, 21)
        ..lineTo(21, 21)
        ..cubicTo(22.1, 21, 23, 20.1, 23, 19)
        ..lineTo(23, 5)
        ..cubicTo(23, 3.9, 22.1, 3, 21, 3)
        ..close()
        ;
      p.style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_mesh_settings':
      final q1 = Path()
        ..moveTo(94.78, 38.74)
        ..lineTo(89.91, 38.74)
        ..cubicTo(89.03, 35.44, 87.69, 32.21, 86.03, 29.24)
        ..lineTo(89.48, 25.81)
        ..cubicTo(91.35, 23.91, 91.35, 20.81, 89.48, 18.94)
        ..lineTo(80.6, 10.08)
        ..cubicTo(78.73, 8.19, 75.62, 8.19, 73.75, 10.08)
        ..lineTo(70.3, 13.51)
        ..cubicTo(67.3, 11.85, 64.22, 10.52, 60.77, 9.63)
        ..lineTo(60.78, 4.87)
        ..cubicTo(60.92, 2.22, 58.69, 0, 56.02, 0)
        ..lineTo(43.61, 0)
        ..cubicTo(40.96, 0, 38.74, 2.2, 38.74, 4.87)
        ..lineTo(38.74, 9.74)
        ..cubicTo(35.44, 10.62, 32.21, 11.96, 29.24, 13.62)
        ..lineTo(25.81, 10.19)
        ..cubicTo(23.91, 8.29, 20.81, 8.29, 18.94, 10.19)
        ..lineTo(10.09, 19.04)
        ..cubicTo(8.19, 20.92, 8.19, 24.02, 10.09, 25.89)
        ..lineTo(13.52, 29.34)
        ..cubicTo(11.86, 32.31, 10.52, 35.42, 9.64, 38.84)
        ..lineTo(4.89, 38.85)
        ..cubicTo(2.22, 38.74, 0, 40.96, 0, 43.61)
        ..lineTo(0, 56.13)
        ..cubicTo(0, 58.78, 2.22, 60.89, 4.89, 60.89)
        ..lineTo(9.76, 60.89)
        ..cubicTo(10.64, 64.21, 11.96, 67.42, 13.64, 70.39)
        ..lineTo(10.19, 73.84)
        ..cubicTo(8.31, 75.71, 8.31, 78.82, 10.19, 80.69)
        ..lineTo(19.04, 89.54)
        ..cubicTo(20.93, 91.43, 24.04, 91.43, 25.91, 89.54)
        ..lineTo(29.34, 86.12)
        ..cubicTo(32.33, 87.78, 35.44, 89.11, 38.86, 90)
        ..lineTo(38.86, 94.87)
        ..cubicTo(38.86, 97.52, 41.08, 99.74, 43.73, 99.74)
        ..lineTo(56.26, 99.74)
        ..cubicTo(58.91, 99.74, 61.13, 97.52, 61.13, 94.87)
        ..lineTo(61.13, 90)
        ..cubicTo(64.45, 89.12, 67.65, 87.78, 70.65, 86.12)
        ..lineTo(74.08, 89.54)
        ..cubicTo(75.95, 91.43, 79.07, 91.43, 80.93, 89.54)
        ..lineTo(89.8, 80.69)
        ..cubicTo(91.67, 78.81, 91.67, 75.71, 89.8, 73.84)
        ..lineTo(86.35, 70.39)
        ..cubicTo(88.01, 67.42, 89.35, 64.32, 90.23, 60.89)
        ..lineTo(95.1, 60.89)
        ..cubicTo(97.75, 60.89, 99.99, 58.67, 99.99, 56)
        ..lineTo(100, 43.63)
        ..cubicTo(99.65, 40.98, 97.43, 38.74, 94.78, 38.74)
        ..close()
        ..moveTo(49.82, 74.74)
        ..cubicTo(36.09, 74.74, 24.91, 63.56, 24.91, 49.82)
        ..cubicTo(24.91, 36.09, 36.09, 24.91, 49.82, 24.91)
        ..cubicTo(63.56, 24.91, 74.73, 36.09, 74.73, 49.82)
        ..cubicTo(74.74, 63.56, 63.56, 74.74, 49.82, 74.74)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_live_mic_on':
      final q1 = Path()
        ..moveTo(12, 15)
        ..cubicTo(13.66, 15, 15, 13.66, 15, 12)
        ..lineTo(15, 6)
        ..cubicTo(15, 4.34, 13.66, 3, 12, 3)
        ..cubicTo(10.34, 3, 9, 4.34, 9, 6)
        ..lineTo(9, 12)
        ..cubicTo(9, 13.66, 10.34, 15, 12, 15)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      final q2 = Path()
        ..moveTo(6, 11)
        ..lineTo(6, 12)
        ..cubicTo(6, 15.31, 8.69, 18, 12, 18)
        ..cubicTo(15.31, 18, 18, 15.31, 18, 12)
        ..lineTo(18, 11)
        ..moveTo(12, 18)
        ..lineTo(12, 21)
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.stroke..strokeWidth = 1.8;
      c.drawPath(q2, p);
      break;
    case 'ic_live_chat':
      final q1 = Path()
        ..moveTo(82.07, 81.02)
        ..cubicTo(82.56, 81.02, 83.26, 81.02, 84.1, 80.92)
        ..cubicTo(90.06, 80.26, 93.98, 76.46, 94.59, 75.84)
        ..cubicTo(99.55, 70.89, 99.75, 64.62, 99.77, 63.32)
        ..lineTo(99.77, 24.8)
        ..cubicTo(99.77, 15.01, 91.86, 7.1, 82.07, 7.1)
        ..lineTo(17.93, 7.1)
        ..cubicTo(8.14, 7.23, 0.24, 15.13, 0.24, 24.92)
        ..lineTo(0.24, 83.28)
        ..cubicTo(0.24, 86.17, 1.87, 88.93, 4.38, 90.31)
        ..cubicTo(5.64, 90.94, 6.89, 91.31, 8.27, 91.31)
        ..cubicTo(9.65, 91.31, 11.28, 90.93, 12.66, 90.05)
        ..lineTo(24.33, 82.52)
        ..cubicTo(25.59, 81.64, 27.09, 81.26, 28.72, 81.26)
        ..cubicTo(46.5, 81.18, 64.28, 81.09, 82.06, 81.01)
        ..close()
        ..moveTo(71.78, 34.08)
        ..cubicTo(71.78, 33.45, 72.03, 32.95, 72.41, 32.57)
        ..cubicTo(72.79, 32.19, 73.29, 31.94, 73.92, 31.94)
        ..lineTo(87.6, 31.94)
        ..cubicTo(88.23, 31.94, 88.73, 32.19, 89.11, 32.57)
        ..cubicTo(89.49, 32.95, 89.74, 33.45, 89.74, 34.08)
        ..lineTo(89.74, 35.84)
        ..cubicTo(89.74, 36.47, 89.49, 36.97, 89.11, 37.35)
        ..cubicTo(88.73, 37.73, 88.23, 37.98, 87.6, 37.98)
        ..lineTo(79.57, 37.98)
        ..cubicTo(79.32, 37.98, 79.19, 37.98, 79.19, 38.23)
        ..lineTo(79.19, 42.12)
        ..cubicTo(79.19, 42.37, 79.19, 42.5, 79.57, 42.5)
        ..lineTo(86.85, 42.5)
        ..cubicTo(87.48, 42.5, 87.98, 42.75, 88.36, 43.13)
        ..cubicTo(88.74, 43.51, 88.99, 44.01, 88.99, 44.64)
        ..lineTo(88.99, 46.02)
        ..cubicTo(88.99, 46.65, 88.74, 47.15, 88.36, 47.53)
        ..cubicTo(87.98, 47.91, 87.48, 48.16, 86.85, 48.16)
        ..lineTo(79.57, 48.16)
        ..cubicTo(79.32, 48.16, 79.19, 48.16, 79.19, 48.41)
        ..lineTo(79.19, 53.05)
        ..cubicTo(79.19, 53.3, 79.19, 53.43, 79.57, 53.43)
        ..lineTo(87.6, 53.43)
        ..cubicTo(88.23, 53.43, 88.73, 53.68, 89.11, 54.06)
        ..cubicTo(89.49, 54.44, 89.74, 54.94, 89.74, 55.57)
        ..lineTo(89.74, 57.33)
        ..cubicTo(89.74, 57.96, 89.49, 58.46, 89.11, 58.84)
        ..cubicTo(88.73, 59.22, 88.23, 59.47, 87.6, 59.47)
        ..lineTo(73.92, 59.47)
        ..cubicTo(73.29, 59.47, 72.79, 59.22, 72.41, 58.84)
        ..cubicTo(72.03, 58.46, 71.78, 57.96, 71.78, 57.33)
        ..lineTo(71.78, 34.11)
        ..close()
        ..moveTo(46.17, 31.95)
        ..lineTo(49.81, 31.95)
        ..cubicTo(50.44, 31.95, 50.94, 32.2, 51.44, 32.58)
        ..cubicTo(51.94, 32.96, 52.19, 33.46, 52.32, 34.09)
        ..lineTo(56.34, 52.29)
        ..lineTo(60.61, 34.09)
        ..cubicTo(60.74, 33.46, 61.11, 32.96, 61.61, 32.58)
        ..cubicTo(62.11, 32.2, 62.61, 31.95, 63.24, 31.95)
        ..lineTo(66.75, 31.95)
        ..cubicTo(67.25, 31.95, 67.75, 32.2, 68.01, 32.58)
        ..cubicTo(68.26, 32.96, 68.39, 33.46, 68.26, 33.96)
        ..lineTo(60.85, 57.3)
        ..cubicTo(60.6, 57.93, 60.35, 58.43, 59.72, 58.81)
        ..cubicTo(59.22, 59.19, 58.59, 59.31, 57.96, 59.31)
        ..lineTo(54.32, 59.31)
        ..cubicTo(53.69, 59.31, 53.06, 59.18, 52.56, 58.81)
        ..cubicTo(52.06, 58.43, 51.68, 57.93, 51.56, 57.3)
        ..lineTo(44.15, 33.96)
        ..cubicTo(44.14, 33.89, 44.01, 33.05, 44.64, 32.43)
        ..cubicTo(45.26, 31.81, 46.08, 31.94, 46.16, 31.95)
        ..close()
        ..moveTo(32.37, 34.08)
        ..cubicTo(32.37, 33.45, 32.62, 32.95, 33, 32.57)
        ..cubicTo(33.38, 32.19, 33.88, 31.94, 34.51, 31.94)
        ..lineTo(38.53, 31.94)
        ..cubicTo(39.16, 31.94, 39.66, 32.19, 40.04, 32.57)
        ..cubicTo(40.42, 32.95, 40.67, 33.45, 40.67, 34.08)
        ..lineTo(40.67, 57.17)
        ..cubicTo(40.67, 57.8, 40.42, 58.3, 40.04, 58.68)
        ..cubicTo(39.66, 59.06, 39.16, 59.31, 38.53, 59.31)
        ..lineTo(34.51, 59.31)
        ..cubicTo(33.88, 59.31, 33.38, 59.06, 33, 58.68)
        ..cubicTo(32.62, 58.3, 32.37, 57.8, 32.37, 57.17)
        ..cubicTo(32.37, 57.17, 32.37, 34.08, 32.37, 34.08)
        ..close()
        ..moveTo(27.47, 57.18)
        ..cubicTo(27.47, 57.81, 27.22, 58.31, 26.84, 58.69)
        ..cubicTo(26.46, 59.07, 25.96, 59.32, 25.33, 59.32)
        ..lineTo(10.9, 59.32)
        ..cubicTo(10.27, 59.32, 9.77, 59.07, 9.39, 58.69)
        ..cubicTo(9.01, 58.31, 8.76, 57.81, 8.76, 57.18)
        ..lineTo(8.76, 34.09)
        ..cubicTo(8.76, 33.46, 9.01, 32.96, 9.39, 32.58)
        ..cubicTo(9.77, 32.2, 10.27, 31.95, 10.9, 31.95)
        ..lineTo(14.29, 31.95)
        ..cubicTo(14.92, 31.95, 15.42, 32.2, 15.8, 32.58)
        ..cubicTo(16.18, 32.96, 16.43, 33.46, 16.43, 34.09)
        ..lineTo(16.43, 52.79)
        ..cubicTo(16.43, 53.04, 16.43, 53.17, 16.81, 53.17)
        ..lineTo(25.34, 53.17)
        ..cubicTo(25.97, 53.17, 26.47, 53.42, 26.85, 53.8)
        ..cubicTo(27.23, 54.18, 27.48, 54.68, 27.48, 55.31)
        ..lineTo(27.48, 57.19)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_send':
      final q1 = Path()
        ..moveTo(2.345, 2.245)
        ..arcToPoint(Offset(3.447, 2.105), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
        ..lineTo(21.45, 11.11)
        ..arcToPoint(Offset(21.45, 12.89), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
        ..lineTo(3.447, 21.89)
        ..arcToPoint(Offset(2.051, 20.68), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
        ..lineTo(4.613, 13)
        ..lineTo(10, 13)
        ..arcToPoint(Offset(10, 11), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: true, clockwise: false)
        ..lineTo(4.613, 11)
        ..lineTo(2.05, 3.316)
        ..arcToPoint(Offset(2.344, 2.245), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_play_static':
      final q1 = Path()
        ..moveTo(6.9, 2.3)
        ..lineTo(10.4, 4.4)
        ..cubicTo(10.4, 4.4, 10.4, 4.4, 10.4, 4.4)
        ..lineTo(10.4, 17.6)
        ..cubicTo(10.4, 17.6, 6.9, 19.7, 6.9, 19.7)
        ..lineTo(6.9, 19.7)
        ..cubicTo(5.2, 20.8, 3, 19.4, 3, 17.3)
        ..lineTo(3, 4.7)
        ..cubicTo(3, 2.6, 5.2, 1.2, 6.9, 2.3)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      final q2 = Path()
        ..moveTo(10.2, 4.3)
        ..lineTo(17.3, 8.6)
        ..cubicTo(19, 9.6, 19, 12.3, 17.3, 13.4)
        ..lineTo(17.3, 13.4)
        ..cubicTo(10.2, 17.7, 10.2, 17.7, 10.2, 17.7)
        ..lineTo(10.2, 17.7)
        ..cubicTo(10.2, 17.7, 10.2, 17.7, 10.2, 17.7)
        ..lineTo(10.2, 4.3)
        ..cubicTo(10.2, 4.3, 10.2, 4.3, 10.2, 4.3)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q2, p);
      break;
    case 'ic_eye':
      final q1 = Path()
        ..moveTo(1140, 588.8)
        ..cubicTo(1131, 575.7, 892.5, 243.8, 600, 243.8)
        ..cubicTo(305.6, 243.8, 69.4, 575.7, 60, 588.8)
        ..cubicTo(56.2, 594.4, 56.2, 603.8, 60, 611.3)
        ..cubicTo(69.4, 624.4, 307.5, 956.3, 600, 956.3)
        ..cubicTo(890.6, 956.3, 1131, 624.4, 1140, 611.3)
        ..cubicTo(1146, 603.8, 1146, 596.3, 1140, 588.8)
        ..close()
        ..moveTo(600, 806.3)
        ..cubicTo(485.6, 806.3, 393.7, 714.4, 393.7, 600)
        ..cubicTo(393.7, 485.6, 485.6, 393.7, 600, 393.7)
        ..cubicTo(714.4, 393.7, 806.3, 485.6, 806.3, 600)
        ..cubicTo(806.3, 714.4, 714.4, 806.3, 600, 806.3)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      break;
    case 'ic_no_videos_found':
      final q1 = Path()
        ..moveTo(82.5, 612)
        ..lineTo(202.9, 612)
        ..lineTo(587.7, 227.3)
        ..cubicTo(569.7, 221.9, 553, 222, 553, 222)
        ..lineTo(82.5, 222)
        ..cubicTo(82.5, 222, 3, 221.5, 3, 277.3)
        ..lineTo(3, 556)
        ..cubicTo(3, 611.7, 82.5, 612, 82.5, 612)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q1, p);
      final q2 = Path()
        ..moveTo(995, 221.5)
        ..lineTo(802, 330.4)
        ..lineTo(802, 503.8)
        ..lineTo(995, 611.7)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q2, p);
      final q3 = Path()
        ..moveTo(404.4, 612)
        ..lineTo(675.6, 612)
        ..cubicTo(675.6, 612, 753.9, 611.7, 753.9, 556)
        ..lineTo(753.9, 277.3)
        ..cubicTo(753.9, 272.2, 753.5, 267.7, 752.4, 263.5)
        ..lineTo(404.4, 612)
        ..close()
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.fill;
      c.drawPath(q3, p);
      c.save();
      c.translate(-169.5, 466.5);
      c.rotate(-0.785398);
      c.scale(0.99999, 0.99999);
        final q4 = Path()
          ..moveTo(-108.5, 410)
          ..lineTo(1065, 410)
          ..lineTo(1065, 465.7)
          ..lineTo(-108.5, 465.7)
          ..close()
          ;
        p..color = Color(0xffffffff)..style = PaintingStyle.fill;
        c.drawPath(q4, p);
      c.restore();
      break;
    case 'ic_voice_studio_radio':
      final q1 = Path()
        ..moveTo(3, 8)
        ..lineTo(21, 8)
        ..lineTo(21, 21)
        ..lineTo(3, 21)
        ..close()
        ..moveTo(3, 8)
        ..lineTo(19, 2)
        ..moveTo(9, 11)
        ..arcToPoint(Offset(9.1, 11), radius: Radius.elliptical(3, 3), rotation: 0, largeArc: true, clockwise: false)
        ..moveTo(15, 13)
        ..lineTo(18, 13)
        ..moveTo(15, 17)
        ..lineTo(18, 17)
        ;
      p..color = Color(0xffffffff)..style = PaintingStyle.stroke..strokeWidth = 1.8;
      c.drawPath(q1, p);
      break;

    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _IkonRavePainter old) =>
      old.nama != nama || old.warnaDasar != warnaDasar;
}
