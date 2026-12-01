import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme/colors.dart';
import 'package:opendash/theme/dash_theme.dart';
import 'package:opendash/theme/signal_colors.dart';
import 'package:opendash/themes/registry.dart';

import 'conformance/palette_contrast_test.dart' show contrast, palettes;

/// The lamp tell-tales keep ISO 2575's colours in every theme and palette:
/// turn signals and low beam green, high beam blue. Riders on Apex could not
/// pick out the turn arrows when they wore the palette's warning amber.
void main() {
  tearDown(() => DashColors.current = DashTheme.dark);

  test('no palette changes them: one green and one blue for a dark ground, one of each for a light one', () {
    for (final (:id, :palette) in palettes) {
      DashColors.current = palette;
      final light = palette.isLight;
      expect(SignalColors.turn, SignalColors.green(light: light), reason: id);
      expect(SignalColors.lowBeam, SignalColors.green(light: light), reason: id);
      expect(SignalColors.highBeam, SignalColors.blue(light: light), reason: id);
      expect(SignalColors.turn, isNot(palette.warning), reason: '$id: not the caution amber');
    }
  });

  test('each reads at 4.5:1 or better on every palette\'s ground', () {
    for (final (:id, :palette) in palettes) {
      for (final (name, c) in [
        ('green', SignalColors.green(light: palette.isLight)),
        ('blue', SignalColors.blue(light: palette.isLight)),
      ]) {
        expect(contrast(c, palette.ink), greaterThanOrEqualTo(4.5), reason: '$id $name on ink');
        expect(contrast(c, palette.inkLift), greaterThanOrEqualTo(4.5), reason: '$id $name on inkLift');
      }
    }
  });

  test('every theme is covered', () {
    expect(palettes.map((p) => p.id.split('/').first).toSet(), {for (final t in themeRegistry) t.id});
  });
}
