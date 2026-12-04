import 'dart:ui';

/// Virtual canvas size. All game art and logic is authored at this resolution.
const double virtualWidth = 480;
const double virtualHeight = 270;

/// Game palette (PLAN.md section 8.3).
class Palette {
  Palette._();

  static const Color inkBlack = Color(0xFF0B0B10);
  static const Color boneWhite = Color(0xFFF4EBD9);

  static const List<Color> crimson = [
    Color(0xFF1A0508),
    Color(0xFF5C0F18),
    Color(0xFFA3182A),
    Color(0xFFE63946),
    Color(0xFFFF9AA2),
    Color(0xFFFFF1F2),
  ];

  static const List<Color> gold = [
    Color(0xFF1A1004),
    Color(0xFF5A3A08),
    Color(0xFFB8741A),
    Color(0xFFF2B134),
    Color(0xFFFFE08A),
    Color(0xFFFFFBE6),
  ];

  static const List<Color> steel = [
    Color(0xFF10131C),
    Color(0xFF2C3550),
    Color(0xFF5F6F99),
    Color(0xFFA9B7D9),
    Color(0xFFE6ECF8),
    Color(0xFFFFFFFF),
  ];
}
