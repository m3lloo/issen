import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/constants.dart';

enum VfxKind { cueGlint, hitBurst, cutLine }

/// One-shot, code-drawn effect (no image assets). Hard-edged and crisp at the
/// integer-scaled canvas. Pops in, then fades, then removes itself.
/// [position] is the effect's centre.
class VfxComponent extends PositionComponent {
  VfxComponent({
    required this.kind,
    required Vector2 position,
    this.duration = 0.25,
    this.angle0 = 0,
    this.size0 = 1,
  }) : super(position: position, priority: 20) {
    _fill = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.fill;
    _line = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
  }

  /// The most important effect in the game: a four-point glint on the opponent.
  factory VfxComponent.cueGlint(Vector2 at) =>
      VfxComponent(kind: VfxKind.cueGlint, position: at, duration: 0.26);

  factory VfxComponent.hitBurst(Vector2 at) =>
      VfxComponent(kind: VfxKind.hitBurst, position: at, duration: 0.3);

  /// Diagonal cut streak across the loser; [angle] in radians.
  factory VfxComponent.cutLine(Vector2 at, double angle) => VfxComponent(
    kind: VfxKind.cutLine,
    position: at,
    duration: 0.32,
    angle0: angle,
  );

  final VfxKind kind;
  final double duration;
  final double angle0;
  final double size0;
  late final Paint _fill;
  late final Paint _line;
  final Path _path = Path();
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= duration) removeFromParent();
  }

  double _r(double v) => v.roundToDouble();

  void _star(
    Canvas c,
    double outer,
    double inner,
    int points,
    double rot,
    Color color,
  ) {
    _path.reset();
    final n = points * 2;
    for (var i = 0; i < n; i++) {
      final a = rot + i * math.pi / points;
      final rad = i.isEven ? outer : inner;
      final x = _r(math.cos(a) * rad), y = _r(math.sin(a) * rad);
      i == 0 ? _path.moveTo(x, y) : _path.lineTo(x, y);
    }
    _path.close();
    _fill.color = color;
    c.drawPath(_path, _fill);
  }

  @override
  void render(Canvas canvas) {
    final p = (_age / duration).clamp(0.0, 1.0);
    final pop = 1 - math.pow(1 - math.min(1.0, p / 0.35), 3).toDouble();
    final fade = p < 0.5 ? 1.0 : 1.0 - (p - 0.5) / 0.5;
    int a(double f) => (f * 255).round().clamp(0, 255);

    switch (kind) {
      case VfxKind.cueGlint:
        final s = (0.3 + 0.9 * pop) * size0;
        // Soft ring.
        _line.color = Palette.gold[4].withAlpha(a(fade * 0.8));
        canvas.drawCircle(Offset.zero, _r(8 + 16 * p), _line);
        // Long thin flare, then the star itself.
        _fill.color = Palette.gold[5].withAlpha(a(fade * 0.8));
        canvas.drawRect(Rect.fromLTWH(_r(-26 * s), -1, _r(52 * s), 1), _fill);
        canvas.drawRect(Rect.fromLTWH(0, _r(-20 * s), 1, _r(40 * s)), _fill);
        _star(
          canvas,
          15 * s,
          3.5 * s,
          4,
          0,
          Palette.gold[3].withAlpha(a(fade)),
        );
        _star(
          canvas,
          12 * s,
          2.5 * s,
          4,
          0,
          Palette.gold[5].withAlpha(a(fade)),
        );
        _star(
          canvas,
          7 * s,
          2 * s,
          4,
          math.pi / 4,
          const Color(0xFFFFFFFF).withAlpha(a(fade)),
        );
      case VfxKind.hitBurst:
        final s = (0.35 + 0.95 * pop) * size0;
        canvas.save();
        canvas.rotate(angle0);
        _star(
          canvas,
          34 * s,
          11 * s,
          9,
          0.2,
          Palette.crimson[2].withAlpha(a(fade)),
        );
        _star(
          canvas,
          26 * s,
          8 * s,
          9,
          0.2,
          Palette.crimson[3].withAlpha(a(fade)),
        );
        _star(
          canvas,
          17 * s,
          6 * s,
          9,
          0.2,
          Palette.crimson[5].withAlpha(a(fade)),
        );
        _fill.color = const Color(0xFFFFFFFF).withAlpha(a(fade));
        canvas.drawCircle(Offset.zero, _r(6 * s), _fill);
        canvas.restore();
      case VfxKind.cutLine:
        // Draws in over the first 20%, then fades.
        final grow = math.min(1.0, p / 0.2);
        final len = 58 * (1 - math.pow(1 - grow, 3).toDouble()) * size0;
        final w = (5.0 * (1 - p * 0.6)).clamp(1.5, 5.0);
        canvas.save();
        canvas.rotate(angle0);
        _path.reset();
        _path
          ..moveTo(_r(-len), 0)
          ..lineTo(0, _r(-w))
          ..lineTo(_r(len), 0)
          ..lineTo(0, _r(w))
          ..close();
        _fill.color = Palette.crimson[3].withAlpha(a(fade * 0.9));
        canvas.save();
        canvas.translate(0, 1);
        canvas.drawPath(_path, _fill);
        canvas.restore();
        _fill.color = const Color(0xFFFFFFFF).withAlpha(a(fade));
        canvas.drawPath(_path, _fill);
        canvas.restore();
    }
  }
}

/// A short burst of gold sparks flying out and falling. Pre-allocated arrays.
class SparkBurst extends PositionComponent {
  SparkBurst({required Vector2 position, int count = 18, math.Random? rng})
    : _n = count,
      super(position: position, priority: 21) {
    final r = rng ?? math.Random();
    _x = List.filled(count, 0.0);
    _y = List.filled(count, 0.0);
    _vx = List.generate(count, (_) => (r.nextDouble() * 2 - 1) * 150);
    _vy = List.generate(count, (_) => -40 - r.nextDouble() * 130);
    _life = List.generate(count, (_) => 0.25 + r.nextDouble() * 0.3);
    _paint = Paint()..isAntiAlias = false;
  }

  final int _n;
  late final List<double> _x, _y, _vx, _vy, _life;
  late final Paint _paint;
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    var alive = false;
    for (var i = 0; i < _n; i++) {
      if (_age > _life[i]) continue;
      alive = true;
      _vy[i] += 420 * dt; // gravity
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
    }
    if (!alive) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < _n; i++) {
      if (_age > _life[i]) continue;
      final f = 1 - _age / _life[i];
      _paint.color = Color.lerp(
        Palette.gold[3],
        const Color(0xFFFFFFFF),
        f,
      )!.withAlpha((255 * (0.3 + 0.7 * f)).round());
      final s = f > 0.5 ? 2.0 : 1.0;
      canvas.drawRect(
        Rect.fromLTWH(_x[i].roundToDouble(), _y[i].roundToDouble(), s, s),
        _paint,
      );
    }
  }
}
