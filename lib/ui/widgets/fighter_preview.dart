import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../game/rig/fighter_look.dart';
import '../../game/rig/fighter_rig.dart';
import '../../game/rig/rig_pose.dart';

/// A living fighter (breathing, swaying, cloth fluttering) drawn by the same
/// rig the game uses. When [active] it crouches into its ready stance.
class FighterPreview extends StatefulWidget {
  const FighterPreview({
    super.key,
    required this.look,
    this.active = false,
    this.phase = 0,
  });

  final FighterLook look;
  final bool active;
  final double phase;

  @override
  State<FighterPreview> createState() => _FighterPreviewState();
}

class _FighterPreviewState extends State<FighterPreview>
    with SingleTickerProviderStateMixin {
  late final FighterRig _rig = FighterRig(widget.look, phase: widget.phase);
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _rig.snap(Poses.idle);
    _ticker = createTicker((elapsed) {
      final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _last = elapsed;
      _rig.update(dt);
      _frame.value++;
    })..start();
  }

  @override
  void didUpdateWidget(FighterPreview old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      if (widget.active) {
        _rig.playSequence([
          RigStep(Poses.ready, 0.12, 0.35),
          RigStep(Poses.idle, 0.4),
        ]);
      } else {
        _rig.play(Poses.idle, seconds: 0.2);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _RigPainter(_rig, _frame),
        size: Size.infinite,
      ),
    );
  }
}

class _RigPainter extends CustomPainter {
  _RigPainter(this.rig, Listenable repaint) : super(repaint: repaint);
  final FighterRig rig;

  @override
  void paint(Canvas canvas, Size size) {
    // The rig is ~100 px tall at height 1; fit it with a little headroom.
    // The rig spans roughly x -34..+64 (hair to sword tip) around the feet.
    final scale = (size.height / 118).clamp(0.5, 6.0).toDouble();
    final fit = size.width / 106;
    final s = scale < fit ? scale : fit;
    canvas.save();
    canvas.translate(size.width / 2 - 14 * s, size.height - 8 * s);
    canvas.scale(s);
    // Ground shadow.
    canvas.drawOval(rig.shadowRect, Paint()..color = const Color(0x66000000));
    rig.render(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RigPainter old) => false;
}
