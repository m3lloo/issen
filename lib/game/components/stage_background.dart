import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/constants.dart';
import '../stage/stage_scene.dart';

/// Themed stage ([StageScene]) plus the two gameplay colour overrides:
/// a gold cue tint over the scene, and the flat kill-flash fill.
///
/// FlameGame.backgroundColor() is not re-read every frame, so the backdrop is
/// drawn here instead.
class StageBackground extends PositionComponent {
  StageBackground({required StageTheme theme})
    : _scene = StageScene(theme),
      _theme = theme,
      super(priority: 0);

  StageScene _scene;
  StageTheme _theme;

  /// Swap to another stage (next opponent).
  set theme(StageTheme t) {
    if (t == _theme) return;
    _scene.dispose();
    _scene = StageScene(t);
    _theme = t;
  }

  /// Full-bleed colour: [Palette.inkBlack] shows the scene untouched, any
  /// other colour tints it (cue) or, with [groundVisible] false, replaces it
  /// entirely (kill flash).
  Color backdrop = Palette.inkBlack;
  bool groundVisible = true;

  final Paint _fill = Paint()..isAntiAlias = false;

  @override
  void update(double dt) => _scene.update(dt);

  @override
  void onRemove() {
    _scene.dispose();
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    const left = -virtualWidth / 2, top = -virtualHeight / 2;
    // Oversized so whole-pixel camera shake never exposes an edge.
    final over = Rect.fromLTRB(left - 16, top - 16, -left + 16, -top + 16);
    if (!groundVisible) {
      _fill.color = backdrop;
      canvas.drawRect(over, _fill);
      return;
    }
    _fill.color = _scene.edgeColor;
    canvas.drawRect(over, _fill);
    canvas.save();
    canvas.translate(left, top);
    _scene.render(canvas);
    canvas.restore();
    if (backdrop != Palette.inkBlack) {
      _fill.color = backdrop.withValues(alpha: 0.6);
      canvas.drawRect(over, _fill);
    }
  }
}
