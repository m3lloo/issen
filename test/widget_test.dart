import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:issen/core/constants.dart';
import 'package:issen/core/pixel_scale.dart';

void main() {
  group('computePixelLayout', () {
    test('picks the largest integer scale that fits', () {
      // 2400x1080 physical (dpr 3): min(5, 4) -> k = 4
      final l = computePixelLayout(const Size(800, 360), 3);
      expect(l.scale, 4);
      expect(l.rect.width * 3, virtualWidth * 4);
      expect(l.rect.height * 3, virtualHeight * 4);
    });

    test('canvas covers a whole number of physical pixels and is centred', () {
      const dpr = 2.625;
      final l = computePixelLayout(const Size(914.285, 411.428), dpr);
      final pxW = l.rect.width * dpr;
      final pxH = l.rect.height * dpr;
      expect(pxW, closeTo(pxW.roundToDouble(), 1e-6));
      expect(pxH, closeTo(pxH.roundToDouble(), 1e-6));
      expect(
        (l.rect.left * dpr),
        closeTo((l.rect.left * dpr).roundToDouble(), 1e-6),
      );
      expect(
        (l.rect.top * dpr),
        closeTo((l.rect.top * dpr).roundToDouble(), 1e-6),
      );
    });

    test('never scales below 1', () {
      final l = computePixelLayout(const Size(200, 100), 1);
      expect(l.scale, 1);
    });
  });
}
