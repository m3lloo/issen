import 'dart:ui';

import 'package:flame/components.dart';

import '../rig/fighter_look.dart';
import '../rig/fighter_rig.dart';
import '../rig/rig_pose.dart';

/// A fighter on the stage. [position] is the point between the feet.
/// All drawing and animation live in [FighterRig]; this adds placement,
/// walking between marks, and mirroring for the fighter on the right.
class SamuraiComponent extends PositionComponent {
  SamuraiComponent({
    required FighterLook look,
    required Vector2 position,
    this.flipX = false,
    double phase = 0,
  }) : rig = FighterRig(look, phase: phase),
       super(position: position, priority: 10) {
    _shadow = Paint()
      ..isAntiAlias = false
      ..color = const Color(0x59000000);
    rig.snap(Poses.idle);
    rig.update(0.001);
  }

  final FighterRig rig;

  /// The enemy stands on the right and faces left.
  final bool flipX;

  late final Paint _shadow;

  bool _moving = false;
  double _fromX = 0, _toX = 0, _t = 0, _dur = 1;

  /// Walk (with the walk cycle) to world x over [seconds], then stand idle.
  void walkTo(double x, double seconds) {
    _moving = true;
    _fromX = position.x;
    _toX = x;
    _t = 0;
    _dur = seconds <= 0 ? 0.0001 : seconds;
    rig.walking = true;
  }

  bool get isMoving => _moving;

  set silhouette(bool v) => rig.silhouette = v;

  @override
  void update(double dt) {
    if (_moving) {
      _t += dt;
      final k = (_t / _dur).clamp(0.0, 1.0);
      final e = 1 - (1 - k) * (1 - k); // ease-out: settles into the mark
      position.x = (_fromX + (_toX - _fromX) * e).roundToDouble();
      if (k >= 1) {
        _moving = false;
        rig.walking = false;
      }
    }
    rig.update(dt);
  }

  @override
  void render(Canvas canvas) {
    if (flipX) {
      canvas.save();
      canvas.scale(-1, 1);
    }
    if (!rig.silhouette) {
      // Ground contact shadow follows the body (lunge, fall).
      canvas.drawOval(rig.shadowRect, _shadow);
    }
    rig.render(canvas);
    if (flipX) canvas.restore();
  }
}
