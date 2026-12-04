import 'dart:ui';

import 'rig/fighter_look.dart';
import 'stage/stage_scene.dart';

/// One fighter: how they look, and how they fight when the AI plays them
/// (PLAN.md section 7). Tune numbers here, not in logic.
class AiProfile {
  const AiProfile({
    required this.name,
    required this.title,
    required this.stage,
    required this.theme,
    required this.baseMs,
    required this.varianceMs,
    required this.minFeints,
    required this.maxFeints,
    required this.tell,
    required this.blurb,
    required this.look,
  });

  final String name;
  final String title;
  final String stage;
  final StageTheme theme;

  /// AI strike time after the cue, and its per-round jitter.
  final int baseMs;
  final int varianceMs;
  final int minFeints;
  final int maxFeints;
  final String tell;

  /// One line shown on the select screen.
  final String blurb;
  final FighterLook look;

  /// Five fighters, slowest AI first. The one you pick is removed from your
  /// ladder; the rest are your opponents in this order.
  static const List<AiProfile> roster = [
    AiProfile(
      name: 'Kenji',
      title: 'Bamboo Initiate',
      stage: 'Misty Bamboo Grove',
      theme: StageTheme.bamboo,
      baseMs: 380,
      varianceMs: 15,
      minFeints: 0,
      maxFeints: 0,
      tell: 'Wide, obvious shoulder drop',
      blurb: 'Eager and honest. Never feints.',
      look: FighterLook(
        kimono: Color(0xFFE8E2D0),
        kimonoShade: Color(0xFFB4AD97),
        kimonoLight: Color(0xFFFFFDF2),
        hakama: Color(0xFF2F7A52),
        hakamaShade: Color(0xFF1D4D34),
        accent: Color(0xFFF2B134),
        skin: Color(0xFFE6B184),
        skinShade: Color(0xFFBE8860),
        hair: Color(0xFF2A1D1A),
        scarf: Color(0xFF3FA36B),
        blade: Color(0xFFB8C4DE),
        bladeGlow: Color(0xFFA9D6FF),
        headgear: Headgear.headband,
      ),
    ),
    AiProfile(
      name: 'Hana',
      title: 'Shrine Dancer',
      stage: 'Sakura Courtyard',
      theme: StageTheme.sakura,
      baseMs: 340,
      varianceMs: 15,
      minFeints: 0,
      maxFeints: 1,
      tell: 'Petals swirl faster before the draw',
      blurb: 'Graceful. Might fake you out once.',
      look: FighterLook(
        kimono: Color(0xFFF6EFEA),
        kimonoShade: Color(0xFFC9BCB8),
        kimonoLight: Color(0xFFFFFFFF),
        hakama: Color(0xFFC23B4A),
        hakamaShade: Color(0xFF8A2434),
        accent: Color(0xFFFF8FA3),
        skin: Color(0xFFF2C9A6),
        skinShade: Color(0xFFCFA180),
        hair: Color(0xFF1A1320),
        scarf: Color(0xFFFF8FA3),
        blade: Color(0xFFD7DCEE),
        bladeGlow: Color(0xFFFFB3C8),
        headgear: Headgear.longHair,
        extra: BodyExtra.obiBow,
        build: 0.92,
        height: 0.98,
      ),
    ),
    AiProfile(
      name: 'Goro',
      title: 'Iron Monk',
      stage: 'Rainy Stone Bridge',
      theme: StageTheme.bridge,
      baseMs: 305,
      varianceMs: 15,
      minFeints: 1,
      maxFeints: 1,
      tell: 'Heavy foot-stomp feint with a camera nudge',
      blurb: 'Immovable. Always one feint.',
      look: FighterLook(
        kimono: Color(0xFFD9822B),
        kimonoShade: Color(0xFFA25F1A),
        kimonoLight: Color(0xFFF5AE55),
        hakama: Color(0xFF3F3640),
        hakamaShade: Color(0xFF27202A),
        accent: Color(0xFFC9A55C),
        skin: Color(0xFFC98E64),
        skinShade: Color(0xFF9F6C48),
        hair: Color(0xFF1B1412),
        scarf: Color(0xFFA25F1A),
        blade: Color(0xFFA6AEC0),
        bladeGlow: Color(0xFFFFC76B),
        headgear: Headgear.kasa,
        extra: BodyExtra.beads,
        build: 1.22,
        height: 1.08,
      ),
    ),
    AiProfile(
      name: 'Kage',
      title: 'Viper Twin',
      stage: 'Moonlit Rooftops',
      theme: StageTheme.rooftop,
      baseMs: 275,
      varianceMs: 12,
      minFeints: 1,
      maxFeints: 2,
      tell: 'Fast double-twitch feint',
      blurb: 'A shadow with venom in the blade.',
      look: FighterLook(
        kimono: Color(0xFF2E2946),
        kimonoShade: Color(0xFF1B1830),
        kimonoLight: Color(0xFF5A5288),
        hakama: Color(0xFF211D34),
        hakamaShade: Color(0xFF14111F),
        accent: Color(0xFF7CFF6B),
        skin: Color(0xFFC9A27C),
        skinShade: Color(0xFF9E7C5B),
        hair: Color(0xFF111018),
        scarf: Color(0xFF6A34C9),
        blade: Color(0xFF93A8A0),
        bladeGlow: Color(0xFF7CFF6B),
        headgear: Headgear.hood,
        extra: BodyExtra.mask,
        build: 0.9,
      ),
    ),
    AiProfile(
      name: 'Yuki',
      title: 'Lady of the Blizzard',
      stage: 'Blizzard Pass',
      theme: StageTheme.blizzard,
      baseMs: 250,
      varianceMs: 12,
      minFeints: 1,
      maxFeints: 1,
      tell: 'Snow obscures motion; audio + eye glint',
      blurb: 'Cold and precise. Fastest of all.',
      look: FighterLook(
        kimono: Color(0xFFB4CDEC),
        kimonoShade: Color(0xFF7F9FCB),
        kimonoLight: Color(0xFFEAF6FF),
        hakama: Color(0xFF3B5190),
        hakamaShade: Color(0xFF263570),
        accent: Color(0xFFBFEAFF),
        skin: Color(0xFFF5DECB),
        skinShade: Color(0xFFD1B6A2),
        hair: Color(0xFFE9F1FF),
        scarf: Color(0xFFBFEAFF),
        blade: Color(0xFFCFE9FF),
        bladeGlow: Color(0xFF8FD3FF),
        headgear: Headgear.longHair,
        extra: BodyExtra.snowCloak,
        build: 0.92,
        height: 1.02,
      ),
    ),
  ];

  /// Opponents for a player who picked [playerIndex]: the other four,
  /// easiest first.
  static List<AiProfile> ladderFor(int playerIndex) => [
    for (var i = 0; i < roster.length; i++)
      if (i != playerIndex) roster[i],
  ];
}
