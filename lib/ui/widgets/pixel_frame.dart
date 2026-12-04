import 'package:flutter/material.dart';

import '../theme.dart';

/// Chamfered-corner panel: border, inner highlight and a tinted offset
/// shadow. Used by buttons, cards and the result dialog.
class PixelFrame extends StatelessWidget {
  const PixelFrame({
    super.key,
    required this.child,
    this.color = UI.panel,
    this.border = const Color(0xFF3A3450),
    this.shadow,
    this.padding = const EdgeInsets.all(UI.s2),
    this.cut = 6,
    this.borderWidth = 2,
  });

  final Widget child;
  final Color color, border;
  final Color? shadow;
  final EdgeInsets padding;
  final double cut, borderWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FramePainter(
        color,
        border,
        shadow ?? border.withValues(alpha: 0.4),
        cut,
        borderWidth,
      ),
      child: Padding(
        // Leave room for the 4px offset shadow on the right/bottom.
        padding: padding + const EdgeInsets.only(right: 4, bottom: 4),
        child: child,
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.fill, this.border, this.shadow, this.cut, this.bw);
  final Color fill, border, shadow;
  final double cut, bw;

  Path _shape(Rect r, double c) => Path()
    ..moveTo(r.left + c, r.top)
    ..lineTo(r.right - c, r.top)
    ..lineTo(r.right, r.top + c)
    ..lineTo(r.right, r.bottom - c)
    ..lineTo(r.right - c, r.bottom)
    ..lineTo(r.left + c, r.bottom)
    ..lineTo(r.left, r.bottom - c)
    ..lineTo(r.left, r.top + c)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(0, 0, size.width - 4, size.height - 4);
    final p = Paint()..isAntiAlias = false;
    canvas.drawPath(
      _shape(body.shift(const Offset(4, 4)), cut),
      p..color = shadow,
    );
    canvas.drawPath(_shape(body, cut), p..color = border);
    final inner = body.deflate(bw);
    canvas.drawPath(_shape(inner, cut - 1), p..color = fill);
    canvas.drawRect(
      Rect.fromLTWH(inner.left + cut, inner.top, inner.width - cut * 2, 1),
      p..color = const Color(0x22FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _FramePainter o) =>
      o.fill != fill || o.border != border || o.shadow != shadow;
}
