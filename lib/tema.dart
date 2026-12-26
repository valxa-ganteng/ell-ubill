import 'package:flutter/material.dart';

const warnaLatar = Color(0xFF09090D);
const warnaPanel = Color(0xFF17171E);
const warnaGaris = Color(0xFF2B2B35);
const warnaTeks = Color(0xFFF8F8FC);
const warnaRedup = Color(0xFFAAAAB7);
const warnaPink = Color(0xFFFF2D78);
const warnaBiru = Color(0xFF4DB8FF);
const warnaHijau = Color(0xFF42D98B);

ThemeData temaAplikasi() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: warnaLatar,
      colorScheme: const ColorScheme.dark(
        primary: warnaPink,
        secondary: warnaBiru,
        surface: warnaPanel,
        onSurface: warnaTeks,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: warnaPanel,
        contentTextStyle: TextStyle(color: warnaTeks),
        behavior: SnackBarBehavior.floating,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF181820),
        hintStyle: const TextStyle(color: warnaRedup),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: warnaGaris),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: warnaGaris),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: warnaPink, width: 1.5),
        ),
      ),
    );

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.small = false});

  final bool small;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'ell '),
          const TextSpan(text: '&', style: TextStyle(color: warnaPink)),
          const TextSpan(text: ' ubill'),
        ]),
        style: TextStyle(
          color: Colors.white,
          fontSize: small ? 22 : 34,
          height: 1,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: small ? -1.2 : -1.8,
        ),
      );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 36, this.blue = false});

  final String name;
  final double size;
  final bool blue;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : String.fromCharCode(trimmed.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: blue
              ? const [Color(0xFF58C7FF), Color(0xFF6D57F5)]
              : const [Color(0xFFFF5A92), Color(0xFFFF9F43)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
          )),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, this.icon, this.color = warnaPink});

  final String text;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(text,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      );
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.background = const Color(0x66000000),
    this.size = 40,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color background;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Material(
        color: background,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Icon(icon, color: color, size: size * 0.52),
          constraints: BoxConstraints.tightFor(width: size, height: size),
          padding: EdgeInsets.zero,
          splashRadius: size / 2,
        ),
      );
}
