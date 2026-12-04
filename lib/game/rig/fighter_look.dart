import 'dart:ui';

enum Headgear { topknot, kasa, headband, hood, longHair }

enum BodyExtra { none, beads, obiBow, mask, snowCloak }

/// Everything that makes one fighter look different from another. The skeleton
/// and animation are shared.
class FighterLook {
  const FighterLook({
    required this.kimono,
    required this.kimonoShade,
    required this.kimonoLight,
    required this.hakama,
    required this.hakamaShade,
    required this.accent,
    required this.skin,
    required this.skinShade,
    required this.hair,
    required this.scarf,
    required this.blade,
    required this.bladeGlow,
    required this.headgear,
    this.extra = BodyExtra.none,
    this.build = 1.0,
    this.height = 1.0,
  });

  final Color kimono;
  final Color kimonoShade;
  final Color kimonoLight;
  final Color hakama;
  final Color hakamaShade;
  final Color accent;
  final Color skin;
  final Color skinShade;
  final Color hair;
  final Color scarf;
  final Color blade;
  final Color bladeGlow;
  final Headgear headgear;
  final BodyExtra extra;

  /// Width multiplier for torso and limbs.
  final double build;

  /// Overall size multiplier.
  final double height;

  /// Darker tint used for shade strips on back-facing limbs.
  Color outlineTint(Color c) => Color.lerp(c, const Color(0xFF000000), 0.35)!;

  static const Color outline = Color(0xFF0D0A14);
  static const Color steelLight = Color(0xFFE6ECF8);
}
