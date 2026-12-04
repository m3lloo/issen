/// One body configuration. Angles are radians, lengths virtual pixels.
///
/// Conventions (character faces +x, y points down, origin = ground between the
/// feet): `lean` tilts the torso forward; hand targets are relative to the
/// shoulder; `sword` is measured from straight down, toward forward
/// (pi/2 = pointing forward, pi = straight up).
class RigPose {
  const RigPose._(this.v);

  factory RigPose({
    double hipH = 32,
    double hipX = 0,
    double lean = 0.06,
    double head = 0,
    double ffx = 15,
    double ffy = 0,
    double fbx = -13,
    double fby = 0,
    double hx = 17,
    double hy = 12,
    double bhx = 12,
    double bhy = 14,
    double sword = 1.30,
    double rot = 0,
    double flare = 0.3,
    double twoHand = 1,
  }) => RigPose._(
    List<double>.unmodifiable([
      hipH, hipX, lean, head, ffx, ffy, fbx, fby, //
      hx, hy, bhx, bhy, sword, rot, flare, twoHand,
    ]),
  );

  final List<double> v;

  static const int count = 16;
  static const int iHipH = 0,
      iHipX = 1,
      iLean = 2,
      iHead = 3,
      iFfx = 4,
      iFfy = 5,
      iFbx = 6,
      iFby = 7,
      iHx = 8,
      iHy = 9,
      iBhx = 10,
      iBhy = 11,
      iSword = 12,
      iRot = 13,
      iFlare = 14,
      iTwoHand = 15;
}

/// The pose library. Tuned by eye with the preview sheet.
class Poses {
  Poses._();

  /// Low guard, katana forward. The breathing/sway is added on top.
  static final idle = RigPose();

  static final walkA = RigPose(
    ffx: 21,
    fbx: -7,
    fby: 4,
    lean: 0.10,
    hx: 16,
    hy: 13,
    flare: 0.8,
  );
  static final walkB = RigPose(
    ffx: 7,
    ffy: 4,
    fbx: -20,
    lean: 0.10,
    hx: 16,
    hy: 13,
    flare: 0.8,
  );

  /// Decoy twitch: the body coils back, hand edges toward the hilt.
  static final feint = RigPose(
    hipH: 29,
    lean: -0.12,
    head: -0.08,
    ffx: 12,
    fbx: -18,
    hx: 11,
    hy: 10,
    bhx: 7,
    bhy: 12,
    sword: 1.0,
    flare: 0.8,
  );

  /// The cue crouch: weight low, blade ready.
  static final ready = RigPose(
    hipH: 26,
    lean: 0.24,
    head: 0.05,
    ffx: 22,
    fbx: -16,
    hx: 20,
    hy: 6,
    bhx: 15,
    bhy: 8,
    sword: 1.52,
    flare: 1.0,
  );

  /// Lethal lunge: long low stance, blade level and extended.
  static final strike = RigPose(
    hipH: 24,
    hipX: 82,
    lean: 0.5,
    head: 0.12,
    ffx: 28,
    fbx: -23,
    hx: 25,
    hy: -2,
    bhx: 19,
    bhy: 0,
    sword: 1.57,
    flare: 1.5,
  );

  static final follow = RigPose(
    hipH: 28,
    hipX: 90,
    lean: 0.32,
    ffx: 22,
    fbx: -19,
    hx: 20,
    hy: 15,
    bhx: 15,
    bhy: 17,
    sword: 0.55,
    flare: 1.1,
  );

  /// Chiburi: blade flicked clean.
  static final flick = RigPose(
    hipH: 30,
    hipX: 90,
    lean: 0.16,
    ffx: 17,
    fbx: -15,
    hx: 19,
    hy: 4,
    bhx: 13,
    bhy: 8,
    sword: 1.05,
    flare: 0.7,
  );

  static final sheathe = RigPose(
    hipH: 32,
    hipX: 90,
    lean: 0.08,
    ffx: 15,
    fbx: -13,
    hx: 14,
    hy: 20,
    bhx: 10,
    bhy: 22,
    sword: 0.35,
    flare: 0.4,
  );

  static final hurt = RigPose(
    hipH: 28,
    hipX: -8,
    lean: -0.5,
    head: -0.38,
    ffx: 10,
    fbx: -18,
    hx: -4,
    hy: -7,
    bhx: -11,
    bhy: -2,
    sword: 0.9,
    twoHand: 0,
    flare: 1.8,
  );

  static final stagger = RigPose(
    hipH: 21,
    hipX: -30,
    lean: -0.85,
    head: -0.5,
    rot: -0.45,
    ffx: 15,
    ffy: 3,
    fbx: -7,
    hx: -8,
    hy: 5,
    bhx: -14,
    bhy: 9,
    sword: 0.5,
    twoHand: 0,
    flare: 1.9,
  );

  static final death = RigPose(
    hipH: 16,
    hipX: -46,
    lean: -0.1,
    head: -0.2,
    rot: -1.5,
    ffx: 13,
    fbx: -9,
    hx: 8,
    hy: 12,
    bhx: 4,
    bhy: 14,
    sword: 0.45,
    twoHand: 0,
    flare: 0.0,
  );

  static final victory = RigPose(
    hipH: 33,
    lean: -0.05,
    head: -0.14,
    ffx: 14,
    fbx: -14,
    hx: 13,
    hy: -20,
    bhx: 5,
    bhy: 2,
    sword: 2.55,
    twoHand: 0,
    flare: 1.1,
  );

  static final victoryLow = RigPose(
    hipH: 31,
    lean: 0.12,
    head: 0.0,
    ffx: 15,
    fbx: -14,
    hx: 14,
    hy: -6,
    bhx: 4,
    bhy: 4,
    sword: 2.1,
    twoHand: 0,
    flare: 0.8,
  );
}
