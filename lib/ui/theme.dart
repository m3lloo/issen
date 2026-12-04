import 'package:flutter/material.dart';

import '../core/constants.dart';

/// UI tokens: 8-pt spacing, four type sizes in one pixel font, colour roles.
class UI {
  UI._();

  static const String font = 'PressStart2P';

  // Spacing (8-pt grid).
  static const double s1 = 8, s2 = 16, s3 = 24, s4 = 32;

  // Type scale: caption / body / title / display.
  static const double tCaption = 8, tBody = 10, tTitle = 16, tDisplay = 32;

  // Colour roles: ~60% dark surface, ~30% panel, ~10% accent.
  static const Color surface = Color(0xFF0B0A14);
  static const Color panel = Color(0xFF16131F);
  static const Color panelHi = Color(0xFF211C30);
  static const Color text = Palette.boneWhite;
  static final Color accent = Palette.gold[3];
  static final Color danger = Palette.crimson[3];
  static final Color textDim = Palette.boneWhite.withValues(alpha: 0.7);
  static final Color textFaint = Palette.boneWhite.withValues(alpha: 0.45);

  static TextStyle style(
    double size,
    Color color, {
    double spacing = 0,
    double height = 1.4,
  }) => TextStyle(
    fontFamily: font,
    fontSize: size,
    color: color,
    letterSpacing: spacing,
    height: height,
  );
}
