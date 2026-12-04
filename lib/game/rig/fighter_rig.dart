import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'fighter_look.dart';
import 'rig_pose.dart';

class _V {
  double x = 0, y = 0;
  void set(double a, double b) {
    x = a;
    y = b;
  }
}

/// One timed step of a scripted animation.
class RigStep {
  const RigStep(this.pose, this.transition, [this.hold = 0]);
  final RigPose pose;

  /// Seconds to blend into [pose].
  final double transition;

  /// Seconds to stay before the next step.
  final double hold;
}

/// Procedural skeleton + renderer for one fighter. Pure `dart:ui`, so the
/// same class draws in the game (Flame) and in menu previews (Flutter).
///
/// Everything is drawn with anti-aliasing off and coordinates rounded to
/// whole pixels, so at the integer-scaled canvas it stays crisp pixel art.
class FighterRig {
  FighterRig(this.look, {this.phase = 0}) {
    _cur.setAll(0, Poses.idle.v);
    _from.setAll(0, Poses.idle.v);
    _to.setAll(0, Poses.idle.v);
    _paint
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.none;
  }

  FighterLook look;

  /// Offsets the idle motion so two fighters never breathe in sync.
  final double phase;

  /// Flat black (the kill flash).
  bool silhouette = false;

  /// Draw a fading ribbon behind the blade tip.
  bool trailOn = false;

  /// Alternate walk poses until set back to false.
  bool get walking => _walking;
  set walking(bool w) {
    if (w == _walking) return;
    _walking = w;
    if (w) {
      _walkT = 0;
      _walkFlip = false;
      _seq = const [];
      _blendTo(Poses.walkA, 0.12);
    } else {
      _blendTo(Poses.idle, 0.18);
    }
  }

  double time = 0;

  // ---- Geometry constants (virtual px at height 1) ----
  static const double _thigh = 18, _shin = 18, _torso = 27;
  static const double _headOff = 9.5, _headR = 8.5;
  static const double _upper = 13, _fore = 13;
  static const double _handleBack = 6, _tsuba = 4, _blade = 44;

  // ---- Animation state ----
  final Float64List _cur = Float64List(RigPose.count);
  final Float64List _from = Float64List(RigPose.count);
  final Float64List _to = Float64List(RigPose.count);
  double _t = 1, _dur = 0.0001;
  bool _walking = false;
  double _walkT = 0;
  bool _walkFlip = false;
  List<RigStep> _seq = const [];
  int _seqI = 0;
  double _seqT = 0;

  void _blendTo(RigPose p, double seconds) {
    _from.setAll(0, _cur);
    _to.setAll(0, p.v);
    _t = 0;
    _dur = math.max(seconds, 0.0001);
  }

  /// Blend to a single pose.
  void play(RigPose p, {double seconds = 0.15}) {
    _seq = const [];
    _walking = false;
    _blendTo(p, seconds);
  }

  /// Run a scripted sequence; the last pose is held.
  void playSequence(List<RigStep> steps) {
    if (steps.isEmpty) return;
    _walking = false;
    _seq = steps;
    _seqI = 0;
    _seqT = 0;
    _blendTo(steps[0].pose, steps[0].transition);
  }

  /// Jump straight to a pose with no blend.
  void snap(RigPose p) {
    _seq = const [];
    _walking = false;
    _cur.setAll(0, p.v);
    _from.setAll(0, p.v);
    _to.setAll(0, p.v);
    _t = 1;
    _clearTrail();
  }

  void update(double dt) {
    time += dt;

    if (_seq.isNotEmpty) {
      _seqT += dt;
      final s = _seq[_seqI];
      if (_seqT >= s.transition + s.hold && _seqI < _seq.length - 1) {
        _seqT = 0;
        _seqI++;
        _blendTo(_seq[_seqI].pose, _seq[_seqI].transition);
      }
    } else if (_walking) {
      _walkT += dt;
      if (_walkT >= 0.2) {
        _walkT = 0;
        _walkFlip = !_walkFlip;
        _blendTo(_walkFlip ? Poses.walkB : Poses.walkA, 0.2);
      }
    }

    if (_t < 1) {
      _t = math.min(1, _t + dt / _dur);
      final k = 1 - math.pow(1 - _t, 3).toDouble(); // ease-out cubic
      for (var i = 0; i < RigPose.count; i++) {
        _cur[i] = _from[i] + (_to[i] - _from[i]) * k;
      }
    }

    _solve();
    _updateTrail();
  }

  // ---- Solved skeleton (all pre-allocated) ----
  final _V _hip = _V(), _neck = _V(), _sh = _V(), _head = _V();
  final _V _hipF = _V(), _hipB = _V();
  final _V _kneeF = _V(), _footF = _V(), _kneeB = _V(), _footB = _V();
  final _V _elbF = _V(), _handF = _V(), _elbB = _V(), _handB = _V();
  final _V _pommel = _V(), _guard = _V(), _tip = _V();
  double _lean = 0, _headAng = 0, _flare = 0, _swordA = 0;
  late final List<_V> _all = [
    _hip, _neck, _sh, _head, _hipF, _hipB, _kneeF, _footF, _kneeB, _footB, //
    _elbF, _handF, _elbB, _handB, _pommel, _guard, _tip,
  ];

  /// Two-bone IK. [bx],[by] choose which way the middle joint bends.
  static void _ik(
    _V root,
    double tx,
    double ty,
    double a,
    double b,
    double bx,
    double by,
    _V mid,
    _V end,
  ) {
    var dx = tx - root.x, dy = ty - root.y;
    var d = math.sqrt(dx * dx + dy * dy);
    final maxD = a + b - 0.01;
    final minD = (a - b).abs() + 0.01;
    if (d > maxD) {
      dx *= maxD / d;
      dy *= maxD / d;
      d = maxD;
    } else if (d < minD) {
      d = minD;
      if (dx == 0 && dy == 0) dy = d;
    }
    end.set(root.x + dx, root.y + dy);
    final ux = dx / d, uy = dy / d;
    final along = (a * a - b * b + d * d) / (2 * d);
    final h = math.sqrt(math.max(0, a * a - along * along));
    final mx = root.x + ux * along, my = root.y + uy * along;
    final px = -uy, py = ux;
    final s = (px * bx + py * by) >= 0 ? 1.0 : -1.0;
    mid.set(mx + px * h * s, my + py * h * s);
  }

  void _solve() {
    final s = look.height;
    final p = _cur;
    // Idle life fades out as the body rotates toward the ground.
    final k = (1 - p[RigPose.iRot].abs() / 0.5).clamp(0.0, 1.0);
    final breath = math.sin(time * 2.3 + phase) * k;
    final sway = math.sin(time * 0.8 + phase * 1.7) * k;

    final hipH = (p[RigPose.iHipH] + breath * 0.7) * s;
    final hipX = (p[RigPose.iHipX] + sway * 1.3) * s;
    _lean = p[RigPose.iLean] + breath * 0.014 + sway * 0.012;
    _headAng =
        _lean + p[RigPose.iHead] + math.sin(time * 1.1 + phase) * 0.035 * k;
    _flare = p[RigPose.iFlare];
    _swordA = p[RigPose.iSword] + math.sin(time * 1.7 + phase) * 0.03 * k;

    _hip.set(hipX, -hipH);
    final ls = math.sin(_lean), lc = math.cos(_lean);
    _neck.set(_hip.x + _torso * s * ls, _hip.y - _torso * s * lc);
    _sh.set(_hip.x + (_torso - 5) * s * ls, _hip.y - (_torso - 5) * s * lc);
    _head.set(
      _neck.x + _headOff * s * math.sin(_headAng),
      _neck.y - _headOff * s * math.cos(_headAng),
    );

    _hipF.set(_hip.x + 2 * s, _hip.y + 1);
    _hipB.set(_hip.x - 2 * s, _hip.y + 1);
    _ik(
      _hipF,
      hipX + p[RigPose.iFfx] * s,
      -p[RigPose.iFfy] * s,
      _thigh * s,
      _shin * s,
      1,
      0,
      _kneeF,
      _footF,
    );
    _ik(
      _hipB,
      hipX + p[RigPose.iFbx] * s,
      -p[RigPose.iFby] * s,
      _thigh * s,
      _shin * s,
      1,
      0,
      _kneeB,
      _footB,
    );

    final hy = p[RigPose.iHy] + breath * 0.8;
    _ik(
      _sh,
      _sh.x + p[RigPose.iHx] * s,
      _sh.y + hy * s,
      _upper * s,
      _fore * s,
      -0.3,
      1,
      _elbF,
      _handF,
    );

    final sd = math.sin(_swordA), cd = math.cos(_swordA);
    _pommel.set(
      _handF.x - sd * _handleBack * s,
      _handF.y - cd * _handleBack * s,
    );
    _guard.set(_handF.x + sd * _tsuba * s, _handF.y + cd * _tsuba * s);
    _tip.set(_guard.x + sd * _blade * s, _guard.y + cd * _blade * s);

    final two = p[RigPose.iTwoHand];
    final gripX = _handF.x - sd * 4.5 * s, gripY = _handF.y - cd * 4.5 * s;
    final manX = _sh.x + p[RigPose.iBhx] * s,
        manY = _sh.y + p[RigPose.iBhy] * s;
    _ik(
      _sh,
      manX + (gripX - manX) * two,
      manY + (gripY - manY) * two,
      _upper * s,
      _fore * s,
      -0.3,
      1,
      _elbB,
      _handB,
    );

    // Whole-body rotation about the hip (falls), then re-plant on the ground.
    final rot = p[RigPose.iRot];
    if (rot != 0) {
      final cr = math.cos(rot), sr = math.sin(rot);
      final ox = _hip.x, oy = _hip.y;
      for (final v in _all) {
        final x = v.x - ox, y = v.y - oy;
        v.x = ox + x * cr - y * sr;
        v.y = oy + x * sr + y * cr;
      }
      _headAng += rot;
      _lean += rot;
    }
    var maxY = -1e9;
    for (final v in [
      _footF,
      _footB,
      _kneeF,
      _kneeB,
      _hip,
      _handF,
      _handB,
      _elbF,
      _elbB,
      _sh,
    ]) {
      if (v.y > maxY) maxY = v.y;
    }
    maxY = math.max(maxY, _head.y + _headR * s);
    for (final v in _all) {
      v.y -= maxY;
    }
  }

  /// Ground contact patch under the body (follows lunges, falls and lying
  /// poses), for drawing a shadow in the caller's coordinate space.
  Rect get shadowRect {
    final minX = math.min(_head.x, math.min(_footF.x, _footB.x)) - 8;
    final maxX = math.max(_head.x, math.max(_footF.x, _footB.x)) + 10;
    final w = math.max(44.0, maxX - minX);
    return Rect.fromCenter(
      center: Offset((minX + maxX) / 2, -2),
      width: w,
      height: 6,
    );
  }

  // ---- Blade trail ----
  static const int _trailCap = 14;
  final Float64List _tx = Float64List(_trailCap);
  final Float64List _ty = Float64List(_trailCap);
  int _trailN = 0;

  void _clearTrail() => _trailN = 0;

  void _updateTrail() {
    if (trailOn) {
      if (_trailN < _trailCap) {
        _trailN++;
      } else {
        for (var i = 0; i < _trailCap - 1; i++) {
          _tx[i] = _tx[i + 1];
          _ty[i] = _ty[i + 1];
        }
      }
      _tx[_trailN - 1] = _tip.x;
      _ty[_trailN - 1] = _tip.y;
    } else if (_trailN > 0) {
      // Shrink from the old end so the ribbon fades out.
      for (var i = 0; i < _trailN - 1; i++) {
        _tx[i] = _tx[i + 1];
        _ty[i] = _ty[i + 1];
      }
      _trailN--;
    }
  }

  // ---- Rendering ----
  final Paint _paint = Paint();
  final Path _path = Path();

  Color _c(Color c) => silhouette ? const Color(0xFF000000) : c;

  double _r(double v) => v.roundToDouble();

  void _stroke(
    Canvas c,
    double ax,
    double ay,
    double bx,
    double by,
    double w,
    Color color,
  ) {
    _paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..color = _c(color);
    c.drawLine(Offset(_r(ax), _r(ay)), Offset(_r(bx), _r(by)), _paint);
  }

  /// Outlined limb segment.
  void _limb(
    Canvas c,
    double ax,
    double ay,
    double bx,
    double by,
    double w,
    Color fill, [
    Color? hi,
  ]) {
    _stroke(c, ax, ay, bx, by, w + 2, FighterLook.outline);
    _stroke(c, ax, ay, bx, by, w, fill);
    if (hi != null && w >= 4) {
      // 1px highlight along the front edge
      final dx = bx - ax, dy = by - ay;
      final l = math.sqrt(dx * dx + dy * dy);
      if (l > 0.5) {
        final nx = -dy / l, ny = dx / l;
        final o = w / 2 - 1;
        _stroke(c, ax + nx * o, ay + ny * o, bx + nx * o, by + ny * o, 1, hi);
      }
    }
  }

  /// Tapered, outlined, shaded limb segment: dark on the back/bottom side,
  /// a 1px highlight on the lit side.
  void _taper(
    Canvas c,
    double ax,
    double ay,
    double bx,
    double by,
    double wa,
    double wb,
    Color fill, {
    Color? shade,
    Color? light,
  }) {
    final dx = bx - ax, dy = by - ay;
    final l = math.sqrt(dx * dx + dy * dy);
    if (l < 0.01) return;
    final nx = -dy / l, ny = dx / l;
    final ha = wa / 2, hb = wb / 2;
    _poly(c, [
      ax + nx * ha, ay + ny * ha, bx + nx * hb, by + ny * hb, //
      bx - nx * hb, by - ny * hb, ax - nx * ha, ay - ny * ha,
    ], fill);
    if (shade != null) {
      _poly(
        c,
        [
          ax + nx * ha, ay + ny * ha, bx + nx * hb, by + ny * hb, //
          bx + nx * (hb - 3),
          by + ny * (hb - 3),
          ax + nx * (ha - 3),
          ay + ny * (ha - 3),
        ],
        shade,
        outline: false,
      );
    }
    if (light != null && wa >= 5) {
      _stroke(
        c,
        ax - nx * (ha - 1),
        ay - ny * (ha - 1),
        bx - nx * (hb - 1),
        by - ny * (hb - 1),
        1,
        light,
      );
    }
  }

  /// Soft joint cap that hides the seam between two tapered segments.
  void _joint(Canvas c, _V j, double r, Color fill) =>
      _dot(c, j.x, j.y, r, fill);

  void _poly(Canvas c, List<double> pts, Color fill, {bool outline = true}) {
    _path.reset();
    _path.moveTo(_r(pts[0]), _r(pts[1]));
    for (var i = 2; i < pts.length; i += 2) {
      _path.lineTo(_r(pts[i]), _r(pts[i + 1]));
    }
    _path.close();
    if (outline) {
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = _c(FighterLook.outline);
      c.drawPath(_path, _paint);
    }
    _paint
      ..style = PaintingStyle.fill
      ..color = _c(fill);
    c.drawPath(_path, _paint);
  }

  void _dot(
    Canvas c,
    double x,
    double y,
    double r,
    Color color, {
    bool outline = false,
  }) {
    if (outline) {
      _paint
        ..style = PaintingStyle.fill
        ..color = _c(FighterLook.outline);
      c.drawCircle(Offset(_r(x), _r(y)), r + 1, _paint);
    }
    _paint
      ..style = PaintingStyle.fill
      ..color = _c(color);
    c.drawCircle(Offset(_r(x), _r(y)), r, _paint);
  }

  void _rect(Canvas c, double x, double y, double w, double h, Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = _c(color);
    c.drawRect(Rect.fromLTWH(_r(x), _r(y), w, h), _paint);
  }

  /// Wavy tapering ribbon (scarf, hair, headband tails).
  void _ribbon(
    Canvas c,
    double x,
    double y,
    Color color, {
    int segs = 6,
    double seg = 5,
    double w0 = 4,
    double amp = 1.5,
    double speed = 5,
    double droop = 1.2,
    double seed = 0,
  }) {
    var px = x, py = y;
    final wind = 0.35 + _flare * 0.65;
    for (var i = 1; i <= segs; i++) {
      final wave =
          math.sin(time * speed - i * 0.9 + phase + seed) *
          amp *
          wind *
          (i * 0.55);
      final nx = x - i * seg * (0.7 + 0.3 * wind);
      final ny = y + i * droop + wave;
      final w = math.max(1.0, w0 * (1 - i / (segs + 1)));
      _stroke(c, px, py, nx, ny, w + 2, FighterLook.outline);
      px = nx;
      py = ny;
    }
    px = x;
    py = y;
    for (var i = 1; i <= segs; i++) {
      final wave =
          math.sin(time * speed - i * 0.9 + phase + seed) *
          amp *
          wind *
          (i * 0.55);
      final nx = x - i * seg * (0.7 + 0.3 * wind);
      final ny = y + i * droop + wave;
      final w = math.max(1.0, w0 * (1 - i / (segs + 1)));
      _stroke(c, px, py, nx, ny, w, color);
      px = nx;
      py = ny;
    }
  }

  // Head-local point -> world.
  double _hxw(double dx, double dy) =>
      _head.x +
      (dx * look.height) * math.cos(_headAng) -
      (dy * look.height) * math.sin(_headAng);
  double _hyw(double dx, double dy) =>
      _head.y +
      (dx * look.height) * math.sin(_headAng) +
      (dy * look.height) * math.cos(_headAng);

  /// Draw the fighter with its feet at the canvas origin, facing +x.
  void render(Canvas c) {
    final s = look.height;
    final b = look.build;
    final L = look;

    // 1. Trailing cloth behind everything.
    _drawBackCloth(c);

    // 2. Back leg (hakama, shaded).
    _poly(c, [
      _hip.x - 7 * b * s,
      _hip.y,
      _hip.x + 7 * b * s,
      _hip.y,
      _kneeF.x + 2,
      _kneeF.y - 2,
      _kneeB.x - 2,
      _kneeB.y - 2,
    ], L.hakamaShade);
    _taper(
      c,
      _hipB.x,
      _hipB.y,
      _kneeB.x,
      _kneeB.y,
      11 * b * s,
      10 * b * s,
      L.hakamaShade,
      shade: L.outlineTint(L.hakamaShade),
    );
    _taper(
      c,
      _kneeB.x,
      _kneeB.y,
      _footB.x,
      _footB.y - 1,
      10 * b * s,
      7 * b * s,
      L.hakamaShade,
      shade: L.outlineTint(L.hakamaShade),
    );
    _joint(c, _kneeB, 4.6 * b * s, L.hakamaShade);
    _foot(c, _footB, L.hakamaShade);

    // 3. Torso: kimono, lapel, obi.
    _drawTorso(c);

    // 4. Back arm (in front of torso, holds the hilt).
    _taper(
      c,
      _sh.x,
      _sh.y,
      _elbB.x,
      _elbB.y,
      8 * b * s,
      7 * b * s,
      L.kimonoShade,
      shade: L.outlineTint(L.kimonoShade),
    );
    _taper(
      c,
      _elbB.x,
      _elbB.y,
      _handB.x,
      _handB.y,
      7 * b * s,
      4.5 * b * s,
      L.kimonoShade,
      shade: L.outlineTint(L.kimonoShade),
    );
    _joint(c, _elbB, 3.2 * b * s, L.kimonoShade);

    // 5. Front leg.
    _taper(
      c,
      _hipF.x,
      _hipF.y,
      _kneeF.x,
      _kneeF.y,
      12 * b * s,
      10.5 * b * s,
      L.hakama,
      shade: L.hakamaShade,
      light: L.kimonoLight.withValues(alpha: 0.35),
    );
    _taper(
      c,
      _kneeF.x,
      _kneeF.y,
      _footF.x,
      _footF.y - 1,
      10.5 * b * s,
      7.5 * b * s,
      L.hakama,
      shade: L.hakamaShade,
      light: L.kimonoLight.withValues(alpha: 0.3),
    );
    _joint(c, _kneeF, 4.9 * b * s, L.hakama);
    _foot(c, _footF, L.hakama);
    // Hakama pleat.
    _stroke(
      c,
      _kneeF.x + 0.5,
      _kneeF.y - 5,
      _kneeF.x - 0.5,
      _kneeF.y + 6,
      1,
      L.hakamaShade,
    );

    // 6. Head.
    _drawHead(c);

    // 7. Sword, then hands over it.
    _drawSword(c);
    _taper(
      c,
      _sh.x,
      _sh.y,
      _elbF.x,
      _elbF.y,
      8.5 * b * s,
      7.5 * b * s,
      L.kimono,
      shade: L.kimonoShade,
      light: L.kimonoLight,
    );
    _taper(
      c,
      _elbF.x,
      _elbF.y,
      _handF.x,
      _handF.y,
      7.5 * b * s,
      4.8 * b * s,
      L.kimono,
      shade: L.kimonoShade,
      light: L.kimonoLight,
    );
    _joint(c, _elbF, 3.6 * b * s, L.kimono);
    // Cuff band.
    _dot(c, _handF.x, _handF.y, 3.6 * s, L.accent);
    _dot(c, _handF.x, _handF.y, 2.6 * s, L.skin, outline: true);
    _dot(c, _handB.x, _handB.y, 2.4 * s, L.skinShade, outline: true);

    _drawTrail(c);
  }

  void _foot(Canvas c, _V f, Color shade) {
    final s = look.height;
    _limb(
      c,
      f.x,
      f.y - 1,
      f.x + 5 * s,
      f.y - 1,
      4 * s,
      const Color(0xFF1A1620),
    );
    _rect(c, f.x + 1, f.y - 3, 4, 1, const Color(0xFFE6DFD0));
  }

  void _drawBackCloth(Canvas c) {
    final L = look;
    final s = look.height;
    // Scarf / sash tails stream behind the neck.
    switch (L.headgear) {
      case Headgear.hood:
        _ribbon(
          c,
          _neck.x - 2 * s,
          _neck.y + 1,
          L.scarf,
          segs: 8,
          seg: 5.5,
          w0: 6,
          amp: 1.8,
          droop: 0.6,
        );
      case Headgear.longHair:
        _ribbon(
          c,
          _hxw(-6, 0),
          _hyw(-6, 0),
          L.hair,
          segs: 9,
          seg: 4.6,
          w0: 7,
          amp: 1.2,
          speed: 3.2,
          droop: 2.4,
          seed: 1.3,
        );
      case Headgear.headband:
        _ribbon(
          c,
          _hxw(-7, -3),
          _hyw(-7, -3),
          L.accent,
          segs: 5,
          seg: 4.5,
          w0: 3,
          amp: 1.4,
          speed: 6,
        );
        _ribbon(
          c,
          _hxw(-7, -2),
          _hyw(-7, -2),
          L.accent,
          segs: 4,
          seg: 4,
          w0: 3,
          amp: 1.2,
          speed: 7,
          seed: 1.0,
        );
      default:
        _ribbon(
          c,
          _neck.x - 2 * s,
          _neck.y + 2,
          L.scarf,
          segs: 6,
          seg: 4.5,
          w0: 4,
          amp: 1.4,
        );
    }
    if (L.extra == BodyExtra.obiBow) {
      final ox = _hip.x + (_neck.x - _hip.x) * 0.15 - 4 * s;
      final oy = _hip.y + (_neck.y - _hip.y) * 0.15;
      _ribbon(
        c,
        ox,
        oy,
        L.accent,
        segs: 4,
        seg: 5,
        w0: 5,
        amp: 1.6,
        speed: 4.2,
        droop: 2,
        seed: 0.5,
      );
      _ribbon(
        c,
        ox,
        oy + 1,
        L.accent,
        segs: 4,
        seg: 4.5,
        w0: 5,
        amp: 1.6,
        speed: 4.6,
        droop: 3.4,
        seed: 2.0,
      );
    }
    if (L.extra == BodyExtra.snowCloak) {
      _ribbon(
        c,
        _sh.x - 3 * s,
        _sh.y + 1,
        L.kimonoLight,
        segs: 7,
        seg: 5,
        w0: 9,
        amp: 1.2,
        speed: 3.4,
        droop: 2.6,
      );
    }
  }

  void _drawTorso(Canvas c) {
    final L = look;
    final s = look.height, b = L.build;
    final nx = math.cos(_lean), ny = math.sin(_lean); // torso normal (forward)
    final w0 = 7.5 * b * s, w1 = 9 * b * s;
    // Back-to-front quad.
    final hx = _hip.x, hy = _hip.y;
    final sx = _sh.x + (_neck.x - _sh.x) * 0.6,
        sy = _sh.y + (_neck.y - _sh.y) * 0.6;
    _poly(c, [
      hx - nx * w0,
      hy - ny * w0,
      hx + nx * w0,
      hy + ny * w0,
      sx + nx * w1,
      sy + ny * w1,
      sx - nx * w1,
      sy - ny * w1,
    ], L.kimono);
    // Back-side shade strip.
    _poly(
      c,
      [
        hx - nx * w0,
        hy - ny * w0,
        hx - nx * (w0 - 3),
        hy - ny * (w0 - 3),
        sx - nx * (w1 - 3),
        sy - ny * (w1 - 3),
        sx - nx * w1,
        sy - ny * w1,
      ],
      L.kimonoShade,
      outline: false,
    );
    // Lapel: V from the neck down toward the obi on the front side.
    final ox = hx + (sx - hx) * 0.22, oy = hy + (sy - hy) * 0.22;
    _stroke(
      c,
      sx + nx * 1,
      sy + ny * 1,
      ox + nx * 3,
      oy + ny * 3,
      2,
      L.kimonoLight,
    );
    _stroke(
      c,
      sx - nx * 2,
      sy - ny * 2,
      ox + nx * 3,
      oy + ny * 3,
      1,
      L.kimonoShade,
    );
    // Obi.
    _poly(c, [
      hx + (sx - hx) * 0.10 - nx * (w0 + 0.5),
      hy + (sy - hy) * 0.10 - ny * (w0 + 0.5),
      hx + (sx - hx) * 0.10 + nx * (w0 + 0.5),
      hy + (sy - hy) * 0.10 + ny * (w0 + 0.5),
      hx + (sx - hx) * 0.24 + nx * (w0 + 0.5),
      hy + (sy - hy) * 0.24 + ny * (w0 + 0.5),
      hx + (sx - hx) * 0.24 - nx * (w0 + 0.5),
      hy + (sy - hy) * 0.24 - ny * (w0 + 0.5),
    ], L.accent);
    // Collar highlight.
    _stroke(
      c,
      _neck.x - nx * 3,
      _neck.y - ny * 3 + 2,
      _neck.x + nx * 4,
      _neck.y + ny * 4 + 2,
      2,
      L.kimonoLight,
    );
    if (L.extra == BodyExtra.beads) {
      for (var i = 0; i < 6; i++) {
        final a = i / 5.0;
        final bx = _neck.x + nx * (3.5 + 3.5 * math.sin(a * math.pi)) - nx * 1;
        final by = _neck.y + 2 + a * 13 * s;
        _dot(c, bx + (sx - hx) * 0.0, by, 1.7, L.accent);
      }
    }
    if (L.extra == BodyExtra.mask) {
      _stroke(
        c,
        sx - nx * 4,
        sy - ny * 4,
        ox + nx * 5,
        oy + ny * 5,
        1,
        L.accent,
      );
    }
  }

  void _drawHead(Canvas c) {
    final L = look;
    final s = look.height;
    final hx = _head.x, hy = _head.y;
    // Neck.
    _stroke(c, _neck.x, _neck.y, hx, hy + 2, 4 * s, L.skinShade);
    final hood = L.headgear == Headgear.hood;

    // Back hair / hood mass behind the face.
    if (hood) {
      _dot(c, hx - 0.5, hy, (_headR + 1.5) * s, L.kimonoShade, outline: true);
    }
    // Skull.
    _dot(c, hx, hy, _headR * s, hood ? L.kimono : L.skin, outline: true);
    if (!hood) {
      // Jaw / chin shading and ear.
      _dot(c, _hxw(2.5, 3.5), _hyw(2.5, 3.5), 3.8 * s, L.skin);
      _dot(c, _hxw(-2.5, 1), _hyw(-2.5, 1), 1.6 * s, L.skinShade);
    }

    // Face: eye (blinks), brow.
    final blink =
        (math.sin(time * 1.3 + phase * 3) > 0.985) ||
        ((time * 0.9 + phase).remainder(3.7) < 0.1);
    final ex = _hxw(3.6, -0.8), ey = _hyw(3.6, -0.8);
    if (hood) {
      // Glowing eye slit.
      _rect(c, ex - 1, ey - 1, 5, 2, blink ? L.kimonoShade : L.accent);
    } else {
      if (blink) {
        _rect(c, ex - 1, ey, 3, 1, const Color(0xFF15101A));
      } else {
        _rect(c, ex - 1, ey - 1, 3, 3, const Color(0xFFF4EBD9));
        _rect(c, ex, ey - 1, 2, 3, const Color(0xFF15101A));
      }
      _stroke(
        c,
        _hxw(1.5, -3.8),
        _hyw(1.5, -3.8),
        _hxw(6.5, -3.2),
        _hyw(6.5, -3.2),
        1,
        const Color(0xFF15101A),
      );
      // Nose and mouth.
      _rect(c, _hxw(7.2, 1.2), _hyw(7.2, 1.2), 1, 2, L.skinShade);
      _rect(c, _hxw(4.2, 4.6), _hyw(4.2, 4.6), 3, 1, const Color(0xFF8A4A44));
    }
    if (L.extra == BodyExtra.mask || hood) {
      // Face mask cloth.
      _poly(
        c,
        [
          _hxw(0, 0.5),
          _hyw(0, 0.5),
          _hxw(7.5, 0.5),
          _hyw(7.5, 0.5),
          _hxw(6.5, 6.5),
          _hyw(6.5, 6.5),
          _hxw(-1, 6),
          _hyw(-1, 6),
        ],
        L.scarf,
        outline: false,
      );
    }

    switch (L.headgear) {
      case Headgear.topknot:
        _hairCap(c, L.hair);
        _dot(c, _hxw(-3, -11), _hyw(-3, -11), 3.2 * s, L.hair, outline: true);
        _rect(c, _hxw(-4, -8.5), _hyw(-4, -8.5), 3, 2, L.accent);
      case Headgear.headband:
        _hairCap(c, L.hair);
        _stroke(
          c,
          _hxw(-7, -3.2),
          _hyw(-7, -3.2),
          _hxw(7, -3.8),
          _hyw(7, -3.8),
          3 * s,
          L.accent,
        );
        // Spiky fringe.
        _stroke(
          c,
          _hxw(2, -7),
          _hyw(2, -7),
          _hxw(7.5, -5),
          _hyw(7.5, -5),
          2,
          L.hair,
        );
      case Headgear.kasa:
        _poly(c, [
          _hxw(0, -21),
          _hyw(0, -21),
          _hxw(14, -5),
          _hyw(14, -5),
          _hxw(-14, -5),
          _hyw(-14, -5),
        ], L.accent);
        _poly(
          c,
          [
            _hxw(0, -21),
            _hyw(0, -21),
            _hxw(-14, -5),
            _hyw(-14, -5),
            _hxw(-3, -5),
            _hyw(-3, -5),
          ],
          L.kimonoShade,
          outline: false,
        );
        _stroke(
          c,
          _hxw(-13, -5),
          _hyw(-13, -5),
          _hxw(13, -5),
          _hyw(13, -5),
          2,
          L.kimonoLight,
        );
        // Chin strap.
        _stroke(
          c,
          _hxw(-4, -4),
          _hyw(-4, -4),
          _hxw(1, 7),
          _hyw(1, 7),
          1,
          L.scarf,
        );
      case Headgear.hood:
        // Hood peak and band.
        _poly(
          c,
          [
            _hxw(-9, 2),
            _hyw(-9, 2),
            _hxw(-8, -8),
            _hyw(-8, -8),
            _hxw(1, -10),
            _hyw(1, -10),
            _hxw(6, -5),
            _hyw(6, -5),
            _hxw(1, -4),
            _hyw(1, -4),
          ],
          L.kimono,
          outline: false,
        );
        _stroke(
          c,
          _hxw(-8, -3),
          _hyw(-8, -3),
          _hxw(7, -3.5),
          _hyw(7, -3.5),
          2,
          L.accent,
        );
      case Headgear.longHair:
        _hairCap(c, L.hair);
        _stroke(
          c,
          _hxw(2, -7.5),
          _hyw(2, -7.5),
          _hxw(7, -4),
          _hyw(7, -4),
          2,
          L.hair,
        );
        // Hairpin.
        _dot(c, _hxw(-4, -7), _hyw(-4, -7), 1.6 * s, L.accent);
        _stroke(
          c,
          _hxw(-4, -7),
          _hyw(-4, -7),
          _hxw(-9, -12),
          _hyw(-9, -12),
          1,
          L.accent,
        );
    }
  }

  void _hairCap(Canvas c, Color hair) {
    _poly(c, [
      _hxw(-8, 4),
      _hyw(-8, 4),
      _hxw(-8.5, -3),
      _hyw(-8.5, -3),
      _hxw(-5, -8),
      _hyw(-5, -8),
      _hxw(2, -8.5),
      _hyw(2, -8.5),
      _hxw(7, -5.5),
      _hyw(7, -5.5),
      _hxw(2, -3.5),
      _hyw(2, -3.5),
      _hxw(-3, -1),
      _hyw(-3, -1),
      _hxw(-4, 5),
      _hyw(-4, 5),
    ], hair);
  }

  void _drawSword(Canvas c) {
    final L = look;
    final s = look.height;
    final sd = math.sin(_swordA), cd = math.cos(_swordA);
    // Perpendicular for the blade curve (spine side).
    final px = cd, py = -sd;
    const segs = 5;
    // Blade outline, steel body, bright edge.
    for (var pass = 0; pass < 3; pass++) {
      var ax = _guard.x, ay = _guard.y;
      for (var i = 1; i <= segs; i++) {
        final t = i / segs;
        final curve = 2.6 * s * t * t;
        final bx = _guard.x + sd * _blade * s * t + px * curve;
        final by = _guard.y + cd * _blade * s * t + py * curve;
        final w =
            (pass == 0
                ? 5.0
                : pass == 1
                ? 3.0
                : 1.0) *
            (1 - 0.3 * t);
        final col = pass == 0
            ? FighterLook.outline
            : pass == 1
            ? L.blade
            : FighterLook.steelLight;
        if (pass == 2) {
          _stroke(
            c,
            ax + px * -0.6,
            ay + py * -0.6,
            bx + px * -0.6,
            by + py * -0.6,
            1,
            L.bladeGlow,
          );
        } else {
          _stroke(c, ax, ay, bx, by, w, col);
        }
        ax = bx;
        ay = by;
      }
    }
    // Tsuba (guard) and handle.
    _stroke(
      c,
      _pommel.x,
      _pommel.y,
      _guard.x,
      _guard.y,
      4 * s,
      FighterLook.outline,
    );
    _stroke(c, _pommel.x, _pommel.y, _guard.x, _guard.y, 2.4 * s, L.accent);
    _stroke(
      c,
      _guard.x - px * 3,
      _guard.y - py * 3,
      _guard.x + px * 3,
      _guard.y + py * 3,
      3,
      FighterLook.outline,
    );
    _stroke(
      c,
      _guard.x - px * 2,
      _guard.y - py * 2,
      _guard.x + px * 2,
      _guard.y + py * 2,
      1,
      const Color(0xFFF2B134),
    );
  }

  void _drawTrail(Canvas c) {
    if (_trailN < 2 || silhouette) return;
    for (var i = 1; i < _trailN; i++) {
      final f = i / (_trailN - 1); // 0 old .. 1 new
      final w = 1 + f * 5;
      _stroke(
        c,
        _tx[i - 1],
        _ty[i - 1],
        _tx[i],
        _ty[i],
        w + 2,
        look.bladeGlow.withValues(alpha: 0.35 * f),
      );
      _stroke(
        c,
        _tx[i - 1],
        _ty[i - 1],
        _tx[i],
        _ty[i],
        w,
        Color.lerp(
          look.bladeGlow,
          const Color(0xFFFFFFFF),
          f,
        )!.withValues(alpha: 0.35 + 0.65 * f),
      );
    }
  }
}
