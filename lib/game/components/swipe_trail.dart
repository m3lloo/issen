import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/constants.dart';

/// Short tapering steel ribbon (~150 ms) that follows the finger.
/// Pre-allocated ring buffer: no allocation while rendering.
class SwipeTrail extends PositionComponent {
  SwipeTrail() : super(priority: 40) {
    _paint = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;
    _clock.start();
  }

  static const int _capacity = 32;
  static const int _lifeUs = 150 * 1000;

  final Float64List _xs = Float64List(_capacity);
  final Float64List _ys = Float64List(_capacity);
  final Int64List _ts = Int64List(_capacity);
  int _head = 0; // next write index
  int _count = 0;
  final Stopwatch _clock = Stopwatch();
  late final Paint _paint;

  /// [x],[y] in world coordinates (virtual pixels, origin at canvas centre).
  void addPoint(double x, double y) {
    if (_count > 0) {
      final last = (_head - 1 + _capacity) % _capacity;
      final dx = x - _xs[last], dy = y - _ys[last];
      if (dx * dx + dy * dy < 1) return; // ignore sub-pixel jitter
    }
    _xs[_head] = x;
    _ys[_head] = y;
    _ts[_head] = _clock.elapsedMicroseconds;
    _head = (_head + 1) % _capacity;
    if (_count < _capacity) _count++;
  }

  void clear() {
    _count = 0;
  }

  @override
  void render(Canvas canvas) {
    if (_count < 2) return;
    final now = _clock.elapsedMicroseconds;
    for (var i = 1; i < _count; i++) {
      final a = (_head - _count + i - 1 + _capacity * 2) % _capacity;
      final b = (a + 1) % _capacity;
      final age = now - _ts[b];
      if (age >= _lifeUs) continue;
      final life = 1 - age / _lifeUs; // 1 = fresh, 0 = gone
      _paint
        ..strokeWidth = (0.5 + 3.5 * life).roundToDouble().clamp(1, 4)
        ..color = Color.lerp(
          Palette.steel[2],
          Palette.steel[5],
          life,
        )!.withValues(alpha: life);
      canvas.drawLine(Offset(_xs[a], _ys[a]), Offset(_xs[b], _ys[b]), _paint);
    }
  }
}
