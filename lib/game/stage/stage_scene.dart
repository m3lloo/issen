import 'dart:math' as math;
import 'dart:ui';

/// Where a duel (or a menu) takes place.
enum StageTheme { bamboo, sakura, bridge, rooftop, blizzard, shrine }

enum _Particle { leaf, petal, rain, snow, firefly, none }

class _Pal {
  const _Pal({
    required this.sky,
    required this.far,
    required this.far2,
    required this.ground,
    required this.groundLine,
    required this.groundDark,
    required this.particle,
  });
  final List<Color> sky;
  final Color far, far2, ground, groundLine, groundDark;
  final _Particle particle;
}

const Map<StageTheme, _Pal> _pals = {
  StageTheme.bamboo: _Pal(
    sky: [Color(0xFF0C1A19), Color(0xFF1B3A33), Color(0xFF4A7A64)],
    far: Color(0xFF1F4238),
    far2: Color(0xFF2B5A48),
    ground: Color(0xFF15231F),
    groundLine: Color(0xFF3A5E4C),
    groundDark: Color(0xFF0F1A17),
    particle: _Particle.leaf,
  ),
  StageTheme.sakura: _Pal(
    sky: [Color(0xFF22142F), Color(0xFF5A2B55), Color(0xFFC9627A)],
    far: Color(0xFF3A2145),
    far2: Color(0xFF52305B),
    ground: Color(0xFF2A1830),
    groundLine: Color(0xFF6A3A62),
    groundDark: Color(0xFF1C1022),
    particle: _Particle.petal,
  ),
  StageTheme.bridge: _Pal(
    sky: [Color(0xFF0A0E17), Color(0xFF1A2434), Color(0xFF3A4E68)],
    far: Color(0xFF151D2B),
    far2: Color(0xFF1E2938),
    ground: Color(0xFF1B202B),
    groundLine: Color(0xFF465266),
    groundDark: Color(0xFF12161E),
    particle: _Particle.rain,
  ),
  StageTheme.rooftop: _Pal(
    sky: [Color(0xFF050813), Color(0xFF0F1838), Color(0xFF2B3C70)],
    far: Color(0xFF0B1126),
    far2: Color(0xFF141C3A),
    ground: Color(0xFF151B36),
    groundLine: Color(0xFF3A4878),
    groundDark: Color(0xFF0E1226),
    particle: _Particle.firefly,
  ),
  StageTheme.blizzard: _Pal(
    sky: [Color(0xFF1A2540), Color(0xFF3B5178), Color(0xFF8099BD)],
    far: Color(0xFF50658A),
    far2: Color(0xFF6A81A6),
    ground: Color(0xFF55698A),
    groundLine: Color(0xFFB5C8E4),
    groundDark: Color(0xFF3F5272),
    particle: _Particle.snow,
  ),
  StageTheme.shrine: _Pal(
    sky: [Color(0xFF06050E), Color(0xFF1A1030), Color(0xFF55203D)],
    far: Color(0xFF150E26),
    far2: Color(0xFF21143A),
    ground: Color(0xFF120D1E),
    groundLine: Color(0xFF3A2650),
    groundDark: Color(0xFF0B0814),
    particle: _Particle.firefly,
  ),
};

/// Parallax-free but alive backdrop, drawn entirely in code at the 480x270
/// virtual resolution (anti-aliasing off, whole-pixel coordinates).
///
/// The static art is baked into a [Picture] once; only particles and star
/// twinkle are animated, so it is cheap to draw every frame.
class StageScene {
  StageScene(this.theme, {this.groundTop = 217, int seed = 7})
    : _pal = _pals[theme]!,
      _rng = math.Random(seed * 131 + theme.index) {
    _bake();
    _initParticles();
  }

  final StageTheme theme;

  /// Virtual-pixel y of the line the fighters stand on.
  final double groundTop;
  final _Pal _pal;
  final math.Random _rng;

  static const double w = 480, h = 270;

  late final Picture _static;
  final Paint _p = Paint()..isAntiAlias = false;
  final Path _path = Path();
  double _t = 0;

  // ---- Particles ----
  static const int _n = 44;
  final List<double> _x = List.filled(_n, 0), _y = List.filled(_n, 0);
  final List<double> _vx = List.filled(_n, 0), _vy = List.filled(_n, 0);
  final List<double> _ph = List.filled(_n, 0);
  final List<double> _stars = []; // x,y,phase triples (night themes)

  /// Colour just outside the 480x270 frame (camera shake margin).
  Color get edgeColor => _pal.sky[1];

  void dispose() => _static.dispose();

  void update(double dt) {
    _t += dt;
    for (var i = 0; i < _n; i++) {
      switch (_pal.particle) {
        case _Particle.leaf:
          _x[i] += (_vx[i] + math.sin(_t * 1.6 + _ph[i]) * 14) * dt;
          _y[i] += _vy[i] * dt;
        case _Particle.petal:
          _x[i] += (_vx[i] + math.sin(_t * 1.1 + _ph[i]) * 22) * dt;
          _y[i] += (_vy[i] + math.cos(_t * 1.3 + _ph[i]) * 5) * dt;
        case _Particle.rain:
          _x[i] += _vx[i] * dt;
          _y[i] += _vy[i] * dt;
        case _Particle.snow:
          _x[i] += (_vx[i] + math.sin(_t * 0.9 + _ph[i]) * 18) * dt;
          _y[i] += _vy[i] * dt;
        case _Particle.firefly:
          _x[i] += math.sin(_t * 0.7 + _ph[i]) * 10 * dt;
          _y[i] += math.cos(_t * 0.9 + _ph[i] * 1.7) * 8 * dt;
        case _Particle.none:
          break;
      }
      _wrap(i);
    }
  }

  void _wrap(int i) {
    final bottom = _pal.particle == _Particle.rain ? h : groundTop + 30;
    if (_y[i] > bottom) {
      _y[i] = -6;
      _x[i] = _rng.nextDouble() * (w + 60) - 30;
    }
    if (_x[i] > w + 30) _x[i] = -30;
    if (_x[i] < -30) _x[i] = w + 30;
    if (_y[i] < -10 && _pal.particle == _Particle.firefly) {
      _y[i] = groundTop - 10;
    }
  }

  void _initParticles() {
    for (var i = 0; i < _n; i++) {
      _x[i] = _rng.nextDouble() * w;
      _y[i] = _rng.nextDouble() * groundTop;
      _ph[i] = _rng.nextDouble() * 6.28;
      switch (_pal.particle) {
        case _Particle.leaf:
          _vx[i] = 6 + _rng.nextDouble() * 10;
          _vy[i] = 14 + _rng.nextDouble() * 14;
        case _Particle.petal:
          _vx[i] = 8 + _rng.nextDouble() * 12;
          _vy[i] = 10 + _rng.nextDouble() * 12;
        case _Particle.rain:
          _vx[i] = -40;
          _vy[i] = 260 + _rng.nextDouble() * 120;
          _y[i] = _rng.nextDouble() * h;
        case _Particle.snow:
          _vx[i] = -18 - _rng.nextDouble() * 28;
          _vy[i] = 22 + _rng.nextDouble() * 40;
        case _Particle.firefly:
          _y[i] = 60 + _rng.nextDouble() * (groundTop - 70);
        case _Particle.none:
          break;
      }
    }
  }

  // ---------------------------------------------------------------- render
  void render(Canvas canvas) {
    canvas.drawPicture(_static);

    // Twinkling stars on night themes.
    for (var i = 0; i < _stars.length; i += 3) {
      final tw = 0.5 + 0.5 * math.sin(_t * 2.2 + _stars[i + 2]);
      _p.color = Color.fromARGB((60 + 150 * tw).round(), 255, 248, 220);
      canvas.drawRect(
        Rect.fromLTWH(
          _stars[i],
          _stars[i + 1],
          tw > 0.8 ? 2 : 1,
          tw > 0.8 ? 2 : 1,
        ),
        _p,
      );
    }

    for (var i = 0; i < _n; i++) {
      final x = _x[i].roundToDouble(), y = _y[i].roundToDouble();
      switch (_pal.particle) {
        case _Particle.leaf:
          _p.color = i.isEven
              ? const Color(0xFF7FBF6A)
              : const Color(0xFF4F9150);
          canvas.drawRect(Rect.fromLTWH(x, y, 3, 2), _p);
          _p.color = const Color(0xFFB6E39A);
          canvas.drawRect(Rect.fromLTWH(x, y, 1, 1), _p);
        case _Particle.petal:
          _p.color = i % 3 == 0
              ? const Color(0xFFFFC2D1)
              : const Color(0xFFFF8FA3);
          canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), _p);
          _p.color = const Color(0xFFFFE4EC);
          canvas.drawRect(Rect.fromLTWH(x, y, 1, 1), _p);
        case _Particle.rain:
          _p.color = const Color(0x88A9C4E6);
          canvas.drawRect(Rect.fromLTWH(x, y, 1, 7), _p);
          if (y > groundTop + 4 && y < groundTop + 9) {
            _p.color = const Color(0x66A9C4E6);
            canvas.drawRect(Rect.fromLTWH(x - 2, y, 5, 1), _p);
          }
        case _Particle.snow:
          _p.color = const Color(0xCCFFFFFF);
          final s = i % 4 == 0 ? 2.0 : 1.0;
          canvas.drawRect(Rect.fromLTWH(x, y, s, s), _p);
        case _Particle.firefly:
          final glow = 0.4 + 0.6 * math.sin(_t * 1.8 + _ph[i]).abs();
          _p.color = Color.fromARGB((50 * glow).round(), 255, 220, 120);
          canvas.drawRect(Rect.fromLTWH(x - 1, y - 1, 4, 4), _p);
          _p.color = Color.fromARGB((120 + 135 * glow).round(), 255, 236, 160);
          canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), _p);
        case _Particle.none:
          break;
      }
    }
  }

  // ------------------------------------------------------------------ bake
  void _bake() {
    final rec = PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
    _sky(c);
    _celestial(c);
    _ridge(c, _pal.far2, baseY: groundTop - 92, amp: 24, seed: 1, step: 4);
    _ridge(c, _pal.far, baseY: groundTop - 62, amp: 18, seed: 2, step: 4);
    switch (theme) {
      case StageTheme.bamboo:
        _bamboo(c);
      case StageTheme.sakura:
        _sakura(c);
      case StageTheme.bridge:
        _bridge(c);
      case StageTheme.rooftop:
        _rooftop(c);
      case StageTheme.blizzard:
        _blizzard(c);
      case StageTheme.shrine:
        _shrine(c);
    }
    _ground(c);
    _static = rec.endRecording();
  }

  Color _lerp3(List<Color> s, double t) => t < 0.5
      ? Color.lerp(s[0], s[1], t * 2)!
      : Color.lerp(s[1], s[2], (t - 0.5) * 2)!;

  void _rect(Canvas c, double x, double y, double ww, double hh, Color col) {
    _p.color = col;
    c.drawRect(
      Rect.fromLTWH(
        x.roundToDouble(),
        y.roundToDouble(),
        ww.roundToDouble(),
        hh.roundToDouble(),
      ),
      _p,
    );
  }

  void _circle(Canvas c, double x, double y, double r, Color col) {
    _p.color = col;
    c.drawCircle(Offset(x.roundToDouble(), y.roundToDouble()), r, _p);
  }

  void _poly(Canvas c, List<double> pts, Color col) {
    _path.reset();
    _path.moveTo(pts[0].roundToDouble(), pts[1].roundToDouble());
    for (var i = 2; i < pts.length; i += 2) {
      _path.lineTo(pts[i].roundToDouble(), pts[i + 1].roundToDouble());
    }
    _path.close();
    _p.color = col;
    c.drawPath(_path, _p);
  }

  void _sky(Canvas c) {
    const bands = 14;
    final bh = (groundTop + 2) / bands;
    for (var i = 0; i < bands; i++) {
      _rect(c, 0, i * bh, w, bh + 1, _lerp3(_pal.sky, i / (bands - 1)));
    }
    if (theme == StageTheme.rooftop ||
        theme == StageTheme.shrine ||
        theme == StageTheme.bridge) {
      final count = theme == StageTheme.bridge ? 14 : 46;
      for (var i = 0; i < count; i++) {
        final x = _rng.nextDouble() * w,
            y = _rng.nextDouble() * (groundTop - 90);
        if (i % 3 == 0) {
          _stars.addAll([
            x.roundToDouble(),
            y.roundToDouble(),
            _rng.nextDouble() * 6.28,
          ]);
        } else {
          _rect(c, x, y, 1, 1, const Color(0x99FFF8DC));
        }
      }
    }
  }

  void _celestial(Canvas c) {
    switch (theme) {
      case StageTheme.bamboo:
        _halo(c, 360, 62, 15, const Color(0xFFE2F6D8));
      case StageTheme.sakura:
        _halo(c, 120, 128, 24, const Color(0xFFFFD9A8));
      case StageTheme.bridge:
        _halo(c, 90, 56, 12, const Color(0x55D8E4F5));
      case StageTheme.rooftop:
        _halo(c, 345, 54, 24, const Color(0xFFF3EFD0));
      case StageTheme.blizzard:
        _halo(c, 380, 70, 14, const Color(0x66F0F6FF));
      case StageTheme.shrine:
        _halo(c, 330, 78, 34, const Color(0xFFF4EBD9));
    }
  }

  void _halo(Canvas c, double x, double y, double r, Color col) {
    final base = col.a;
    for (var i = 3; i >= 1; i--) {
      _circle(c, x, y, r + i * 7, col.withValues(alpha: base * 0.07 * (4 - i)));
    }
    _circle(c, x, y, r, col);
    // crater / shading for a hint of texture
    _circle(c, x - r * 0.3, y - r * 0.2, r * 0.25, const Color(0x14000000));
    _circle(c, x + r * 0.35, y + r * 0.3, r * 0.18, const Color(0x12000000));
  }

  void _ridge(
    Canvas c,
    Color col, {
    required double baseY,
    required double amp,
    required int seed,
    required int step,
  }) {
    final ph1 = seed * 1.7, ph2 = seed * 3.1;
    final pts = <double>[0, groundTop + 2];
    for (var x = 0; x <= w; x += step) {
      final y =
          baseY +
          math.sin(x * 0.013 + ph1) * amp * 0.6 +
          math.sin(x * 0.031 + ph2) * amp * 0.3 +
          math.sin(x * 0.07 + ph1 * 2) * amp * 0.1;
      pts
        ..add(x.toDouble())
        ..add((y / 2).roundToDouble() * 2);
    }
    pts.addAll([w, groundTop + 2]);
    _poly(c, pts, col);
  }

  // -------------------------------------------------------------- themes
  void _bamboo(Canvas c) {
    // Two depths of stalks, near ones frame the edges only.
    for (var layer = 0; layer < 2; layer++) {
      final far = layer == 0;
      final col = far ? const Color(0xFF25503F) : const Color(0xFF18382B);
      final hi = far ? const Color(0xFF3A6B55) : const Color(0xFF2A5842);
      var x = far ? 8.0 : 0.0;
      while (x < w) {
        final inFightZone = x > 70 && x < 410;
        if (!far && inFightZone) {
          x += 30;
          continue;
        }
        final sw = far ? 4.0 + _rng.nextInt(2) : 8.0 + _rng.nextInt(3);
        _rect(c, x, 0, sw, groundTop, col);
        _rect(c, x, 0, 1, groundTop, hi);
        final gap = far ? 22 : 30;
        for (var y = 12 + _rng.nextInt(10); y < groundTop; y += gap) {
          _rect(
            c,
            x - 1,
            y.toDouble(),
            sw + 2,
            2,
            far ? const Color(0xFF1A3D31) : const Color(0xFF0F2619),
          );
          _rect(c, x - 1, y.toDouble(), sw + 2, 1, hi);
        }
        // leaf sprigs
        for (var k = 0; k < (far ? 2 : 3); k++) {
          final ly = 20 + _rng.nextInt((groundTop - 60).toInt());
          final dir = _rng.nextBool() ? 1.0 : -1.0;
          for (var j = 0; j < 3; j++) {
            _rect(
              c,
              x + sw / 2 + dir * (3 + j * 4),
              ly + j * 2.0,
              5,
              2,
              far ? const Color(0xFF356B50) : const Color(0xFF244D38),
            );
          }
        }
        x += (far ? 26 : 56) + _rng.nextInt(far ? 16 : 24);
      }
    }
    // Low mist.
    for (var i = 0; i < 4; i++) {
      _rect(
        c,
        0,
        groundTop - 46 + i * 11,
        w,
        10,
        Color.fromARGB(18 + i * 8, 200, 240, 220),
      );
    }
  }

  void _sakura(Canvas c) {
    // Torii gate in the distance.
    const gx = 240.0;
    final gy = groundTop;
    const red = Color(0xFF9E2634),
        redDark = Color(0xFF6E1824),
        blk = Color(0xFF1A1018);
    _rect(c, gx - 46, gy - 78, 9, 78, red);
    _rect(c, gx + 37, gy - 78, 9, 78, red);
    _rect(c, gx - 46, gy - 78, 2, 78, const Color(0xFFC0404F));
    _rect(c, gx + 37, gy - 78, 2, 78, const Color(0xFFC0404F));
    _rect(c, gx - 46, gy - 14, 9, 14, blk);
    _rect(c, gx + 37, gy - 14, 9, 14, blk);
    _poly(c, [
      gx - 66,
      gy - 84,
      gx - 58,
      gy - 92,
      gx + 58,
      gy - 92,
      gx + 66,
      gy - 84,
      gx + 60,
      gy - 78,
      gx - 60,
      gy - 78,
    ], blk);
    _poly(c, [
      gx - 63,
      gy - 85,
      gx - 56,
      gy - 91,
      gx + 56,
      gy - 91,
      gx + 63,
      gy - 85,
      gx + 58,
      gy - 80,
      gx - 58,
      gy - 80,
    ], red);
    _rect(c, gx - 56, gy - 62, 112, 6, redDark);
    _rect(c, gx - 56, gy - 62, 112, 2, red);
    _rect(c, gx - 5, gy - 78, 10, 16, blk);
    // Two blossom trees framing the arena.
    for (final tx in [52.0, 428.0]) {
      _poly(c, [
        tx - 7,
        gy,
        tx - 4,
        gy - 70,
        tx + 5,
        gy - 70,
        tx + 9,
        gy,
      ], const Color(0xFF2A1A22));
      _rect(c, tx - 2, gy - 70, 2, 70, const Color(0xFF45303A));
      for (var i = 0; i < 11; i++) {
        final ox = (_rng.nextDouble() - 0.5) * 70,
            oy = (_rng.nextDouble() - 0.5) * 36;
        final r = 13 + _rng.nextDouble() * 9;
        _circle(
          c,
          tx + ox,
          gy - 92 + oy,
          r,
          i.isEven ? const Color(0xFFC96485) : const Color(0xFFE08AA4),
        );
      }
      for (var i = 0; i < 16; i++) {
        _circle(
          c,
          tx + (_rng.nextDouble() - 0.5) * 78,
          gy - 92 + (_rng.nextDouble() - 0.5) * 40,
          3,
          const Color(0xFFFFC2D1),
        );
      }
    }
  }

  void _bridge(Canvas c) {
    // Distant pagoda.
    const px = 372.0;
    final pg = groundTop - 24;
    const sil = Color(0xFF0F1622);
    _rect(c, px - 14, pg - 70, 28, 70, sil);
    for (var i = 0; i < 3; i++) {
      final y = pg - 24 - i * 22.0;
      _poly(c, [
        px - 30 + i * 6,
        y + 6,
        px - 22 + i * 6,
        y - 2,
        px + 22 - i * 6,
        y - 2,
        px + 30 - i * 6,
        y + 6,
      ], sil);
    }
    _rect(c, px - 1, pg - 118, 3, 20, sil);
    // Stone railing with lanterns.
    final ry = groundTop - 26;
    _rect(c, 0, ry, w, 26, const Color(0xFF232A38));
    _rect(c, 0, ry, w, 3, const Color(0xFF3A4558));
    _rect(c, 0, ry + 3, w, 1, const Color(0xFF151A24));
    for (var x = 0.0; x < w; x += 40) {
      _rect(c, x, ry + 8, 40, 1, const Color(0xFF181D29));
      _rect(
        c,
        x + (x ~/ 40).isEven.toString().length * 0 + 20,
        ry + 3,
        1,
        5,
        const Color(0xFF181D29),
      );
    }
    for (final lx in [40.0, 200.0, 360.0, 460.0]) {
      _rect(c, lx - 3, ry - 32, 6, 32, const Color(0xFF1A1F2B));
      _circle(c, lx, ry - 40, 15, const Color(0x1AFFB45A));
      _circle(c, lx, ry - 40, 10, const Color(0x26FFB45A));
      _rect(c, lx - 5, ry - 46, 10, 12, const Color(0xFFD9772B));
      _rect(c, lx - 5, ry - 46, 10, 2, const Color(0xFF6A3A18));
      _rect(c, lx - 3, ry - 44, 2, 8, const Color(0xFFFFC27A));
    }
  }

  void _rooftop(Canvas c) {
    // City skyline with lit windows.
    var x = -6.0;
    while (x < w) {
      final bw = 26.0 + _rng.nextInt(30);
      final bh = 34.0 + _rng.nextInt(70);
      final by = groundTop - 20 - bh;
      _rect(c, x, by, bw, bh + 24, const Color(0xFF0B1026));
      _rect(c, x, by, bw, 2, const Color(0xFF1A2348));
      for (var wy = by + 8; wy < groundTop - 22; wy += 10) {
        for (var wx = x + 5; wx < x + bw - 5; wx += 9) {
          if (_rng.nextDouble() < 0.28) {
            _rect(
              c,
              wx,
              wy,
              3,
              4,
              _rng.nextBool()
                  ? const Color(0xFFF2B134)
                  : const Color(0xFFFFD98A),
            );
          }
        }
      }
      x += bw + 2 + _rng.nextInt(6);
    }
    // Roof ridge ornaments on both sides.
    for (final ox in [30.0, 450.0]) {
      _poly(c, [
        ox - 22,
        groundTop,
        ox - 14,
        groundTop - 26,
        ox - 4,
        groundTop - 36,
        ox + 4,
        groundTop - 30,
        ox + 22,
        groundTop,
      ], const Color(0xFF0A0E20));
      _rect(c, ox - 3, groundTop - 40, 5, 8, const Color(0xFF0A0E20));
    }
  }

  void _blizzard(Canvas c) {
    // Snow-capped peaks.
    for (final peak in [
      [70.0, groundTop - 120, 70.0],
      [190.0, groundTop - 96, 60.0],
      [330.0, groundTop - 132, 80.0],
      [440.0, groundTop - 100, 62.0],
    ]) {
      final px = peak[0], py = peak[1], pw = peak[2];
      _poly(c, [
        px - pw,
        groundTop,
        px,
        py,
        px + pw,
        groundTop,
      ], const Color(0xFF5A7096));
      _poly(c, [
        px,
        py,
        px + pw,
        groundTop,
        px + 8,
        groundTop,
      ], const Color(0xFF455A7E));
      _poly(c, [
        px - pw * 0.32,
        py + pw * 0.62,
        px,
        py,
        px + pw * 0.32,
        py + pw * 0.62,
        px + 8,
        py + pw * 0.44,
        px - 6,
        py + pw * 0.52,
      ], const Color(0xFFE6F0FF));
    }
    // Pines on both flanks.
    for (final px in [24.0, 54.0, 84.0, 396.0, 426.0, 456.0]) {
      final ph = 44 + _rng.nextInt(26);
      _rect(c, px - 1, groundTop - 6, 3, 6, const Color(0xFF1A2536));
      for (var i = 0; i < 4; i++) {
        final yy = groundTop - 6 - i * ph / 4;
        final ww = 16 - i * 3.0;
        _poly(c, [
          px - ww,
          yy,
          px,
          yy - ph / 3,
          px + ww,
          yy,
        ], const Color(0xFF1F3045));
        _poly(c, [
          px - ww,
          yy,
          px,
          yy - ph / 3,
          px - 2,
          yy - ph / 3 + 2,
          px - ww + 3,
          yy,
        ], const Color(0xFF2C4560));
        _rect(c, px - ww + 2, yy - 2, ww, 2, const Color(0xCCDCEBFF));
      }
    }
    for (var i = 0; i < 3; i++) {
      _rect(
        c,
        0,
        groundTop - 40 + i * 12,
        w,
        12,
        Color.fromARGB(14 + i * 8, 230, 240, 255),
      );
    }
  }

  void _shrine(Canvas c) {
    final gy = groundTop;
    const red = Color(0xFFB02A3A),
        redDark = Color(0xFF6E1824),
        blk = Color(0xFF14090F);
    const gx = 168.0;
    _rect(c, gx - 40, gy - 150, 14, 150, red);
    _rect(c, gx + 26, gy - 150, 14, 150, red);
    _rect(c, gx - 40, gy - 150, 3, 150, const Color(0xFFD9505F));
    _rect(c, gx + 26, gy - 150, 3, 150, const Color(0xFFD9505F));
    _rect(c, gx - 40, gy - 24, 14, 24, blk);
    _rect(c, gx + 26, gy - 24, 14, 24, blk);
    _poly(c, [
      gx - 78,
      gy - 160,
      gx - 64,
      gy - 176,
      gx + 64,
      gy - 176,
      gx + 78,
      gy - 160,
      gx + 70,
      gy - 150,
      gx - 70,
      gy - 150,
    ], blk);
    _poly(c, [
      gx - 74,
      gy - 161,
      gx - 62,
      gy - 174,
      gx + 62,
      gy - 174,
      gx + 74,
      gy - 161,
      gx + 66,
      gy - 153,
      gx - 66,
      gy - 153,
    ], red);
    _rect(c, gx - 62, gy - 124, 124, 9, redDark);
    _rect(c, gx - 62, gy - 124, 124, 3, red);
    _rect(c, gx - 6, gy - 150, 12, 26, blk);
    // Hanging paper lanterns.
    for (final lx in [60.0, 280.0, 420.0]) {
      _rect(c, lx, 0, 1, 40 + lx % 30, const Color(0xFF3A2A44));
      final ly = 40 + lx % 30;
      _circle(c, lx, ly + 10, 19, const Color(0x1AFFB45A));
      _rect(c, lx - 7, ly, 15, 20, const Color(0xFFC9522B));
      _rect(c, lx - 7, ly, 15, 3, const Color(0xFF5A2410));
      _rect(c, lx - 7, ly + 17, 15, 3, const Color(0xFF5A2410));
      _rect(c, lx - 4, ly + 3, 3, 14, const Color(0xFFFFB074));
    }
  }

  void _ground(Canvas c) {
    _rect(c, 0, groundTop, w, h - groundTop, _pal.ground);
    // Perspective bands: darker toward the camera.
    for (var i = 0; i < 4; i++) {
      _rect(
        c,
        0,
        groundTop + 8 + i * 13,
        w,
        13,
        i.isEven
            ? _pal.groundDark.withValues(alpha: 0.35)
            : const Color(0x00000000),
      );
    }
    _rect(c, 0, groundTop, w, 1, _pal.groundLine);
    _rect(c, 0, groundTop + 1, w, 1, _pal.groundLine.withValues(alpha: 0.35));
    // Texture specks.
    for (var i = 0; i < 70; i++) {
      final x = _rng.nextDouble() * w,
          y = groundTop + 4 + _rng.nextDouble() * (h - groundTop - 6);
      _rect(
        c,
        x,
        y,
        1.0 + _rng.nextInt(3),
        1,
        _pal.groundLine.withValues(alpha: 0.18 + _rng.nextDouble() * 0.2),
      );
    }
    if (theme == StageTheme.bridge) {
      // Wet stone shine.
      for (var i = 0; i < 5; i++) {
        _rect(
          c,
          40 + i * 90.0,
          groundTop + 12 + (i % 3) * 14,
          46,
          1,
          const Color(0x40A9C4E6),
        );
      }
    }
  }
}
