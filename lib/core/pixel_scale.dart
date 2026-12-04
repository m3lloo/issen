import 'dart:math' as math;
import 'dart:ui';

import 'constants.dart';

/// Where the virtual canvas sits on screen, in **logical** pixels, chosen so
/// that it covers a whole number of **physical** pixels per virtual pixel.
class PixelLayout {
  const PixelLayout({required this.scale, required this.rect});

  /// Physical pixels per virtual pixel (always an integer >= 1).
  final int scale;

  /// Canvas rectangle in logical pixels, snapped to the physical pixel grid.
  final Rect rect;
}

/// `k = max(1, floor(min(pxW / 480, pxH / 270)))` (PLAN.md section 3).
///
/// [logicalSize] is the available screen size in logical pixels and
/// [devicePixelRatio] converts it to physical pixels.
PixelLayout computePixelLayout(Size logicalSize, double devicePixelRatio) {
  final pxW = logicalSize.width * devicePixelRatio;
  final pxH = logicalSize.height * devicePixelRatio;

  final k = math.max(
    1,
    math.min(pxW / virtualWidth, pxH / virtualHeight).floor(),
  );

  final canvasPxW = virtualWidth * k;
  final canvasPxH = virtualHeight * k;

  // Snap the offset to whole physical pixels so no row/column is blended.
  final leftPx = ((pxW - canvasPxW) / 2).floorToDouble();
  final topPx = ((pxH - canvasPxH) / 2).floorToDouble();

  return PixelLayout(
    scale: k,
    rect: Rect.fromLTWH(
      leftPx / devicePixelRatio,
      topPx / devicePixelRatio,
      canvasPxW / devicePixelRatio,
      canvasPxH / devicePixelRatio,
    ),
  );
}
