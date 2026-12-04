import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../theme.dart';
import 'pixel_frame.dart';

/// Chamfered button. Min height 52 (>= 44 tap target); press nudges it into
/// its shadow.
class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.minWidth = 150,
  });

  final String label;
  final VoidCallback onPressed;
  final bool primary;
  final double minWidth;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        transform: Matrix4.translationValues(_down ? 3 : 0, _down ? 3 : 0, 0),
        constraints: BoxConstraints(minWidth: widget.minWidth, minHeight: 52),
        child: PixelFrame(
          color: p ? Palette.crimson[2] : UI.panelHi,
          border: p ? Palette.crimson[4] : const Color(0xFF5A5278),
          shadow: _down
              ? Colors.transparent
              : (p ? Palette.crimson[1] : const Color(0xFF0A0812)),
          padding: const EdgeInsets.symmetric(horizontal: UI.s3, vertical: 14),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              style: UI.style(
                UI.tBody,
                p ? Palette.crimson[5] : UI.text,
                spacing: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
