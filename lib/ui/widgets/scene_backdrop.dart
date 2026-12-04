import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../game/stage/stage_scene.dart';

/// Animated [StageScene] behind a Flutter screen, scaled to cover.
class SceneBackdrop extends StatefulWidget {
  const SceneBackdrop({super.key, required this.theme, this.dim = 0.0});
  final StageTheme theme;

  /// 0..1 black overlay so foreground text stays readable.
  final double dim;

  @override
  State<SceneBackdrop> createState() => _SceneBackdropState();
}

class _SceneBackdropState extends State<SceneBackdrop>
    with SingleTickerProviderStateMixin {
  late StageScene _scene = StageScene(widget.theme);
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _last = e;
      _scene.update(dt);
      _frame.value++;
    })..start();
  }

  @override
  void didUpdateWidget(SceneBackdrop old) {
    super.didUpdateWidget(old);
    if (old.theme != widget.theme) {
      _scene.dispose();
      _scene = StageScene(widget.theme);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _BackdropPainter(() => _scene, widget.dim, _frame),
        size: Size.infinite,
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.scene, this.dim, Listenable repaint)
    : super(repaint: repaint);
  final StageScene Function() scene;
  final double dim;

  @override
  void paint(Canvas canvas, Size size) {
    // Cover-fit the 480x270 scene (crops, never stretches).
    final sx = size.width / StageScene.w, sy = size.height / StageScene.h;
    final s = sx > sy ? sx : sy;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - StageScene.w * s) / 2,
      size.height - StageScene.h * s,
    );
    canvas.scale(s);
    scene().render(canvas);
    canvas.restore();
    if (dim > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, dim),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => old.dim != dim;
}
