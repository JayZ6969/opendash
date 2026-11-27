import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/main.dart';

// 2026-11-27: a boot came up at density 480 before the scooter put 236
// back. Where a touch lands follows the canvas at any density; how far a
// finger may slide and still tap must too.
void main() {
  test('the tap slop is the same physical distance at any density', () {
    double physical(double dpr) => DesignCanvas.touchSlopFor(Size(1280 / dpr, 768 / dpr)) * dpr;
    expect(DesignCanvas.touchSlopFor(const Size(1280 / 1.475, 768 / 1.475)), closeTo(18, 0.1),
        reason: "Flutter's default at the head unit's own density");
    for (final dpr in [1.0, 1.475, 2.0, 3.0]) {
      expect(physical(dpr), closeTo(DesignCanvas.touchSlopDesign, 0.01), reason: 'dpr $dpr');
    }
  });

  test('a canvas with no size yet keeps a usable slop', () {
    expect(DesignCanvas.touchSlopFor(Size.zero), DesignCanvas.touchSlopDesign);
  });
}
