import 'dart:math' as math;
import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme/dash_theme.dart';

/// WCAG contrast: 4.5 for text, 3 for a gauge arc, an icon or text of 24 px
/// and up. A palette that fails one of these is unreadable in sunlight
/// somewhere: until 2026-11-28 the Light theme drew its turn-signal amber
/// at 2.9 and the charging arc at 2.2.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final t in DashTheme.builtIn) {
    test('${t.name} is readable', () {
      void atLeast(String what, Color fg, Color bg, double min) =>
          expect(contrast(fg, bg), greaterThanOrEqualTo(min), reason: '${t.name}: $what');

      atLeast('text on the ground', t.bone, t.ink, 7);
      atLeast('text on a card', t.bone, t.inkLift, 7);
      for (final ground in [t.ink, t.inkLift]) {
        atLeast('captions', t.ash, ground, 4.5);
        atLeast('fault red, also as text', t.critical, ground, 4.5);
        atLeast('warning amber, also as text', t.warning, ground, 4.5);
      }
      for (final mode in DashTheme.accentModes) {
        atLeast('$mode accent', t.accentNamed(mode), t.ink, 3);
      }
      atLeast('My Mode accent', t.custom, t.ink, 3);
      // The mode ladder's idle rows are ash at 80%, 24 px and up.
      atLeast('idle mode names', Color.lerp(t.ink, t.ash, 0.8)!, t.ink, 3);
    });
  }

  test('no mode accent can be taken for the fault red', () {
    for (final t in DashTheme.builtIn) {
      for (final mode in DashTheme.accentModes) {
        final a = HSLColor.fromColor(t.accentNamed(mode)), c = HSLColor.fromColor(t.critical);
        final hue = (a.hue - c.hue).abs();
        final apart = math.min(hue, 360 - hue);
        // Grey has no hue to confuse.
        if (a.saturation < 0.25) continue;
        expect(apart, greaterThanOrEqualTo(12), reason: '${t.name}: $mode against critical');
      }
    }
  });
}
