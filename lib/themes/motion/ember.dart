import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Ember: a capsule of light over a sunset road. Ticks around its edge
/// light with the speed; at a stop the road's lines run toward the horizon
/// and the hills drift by, slowed to a crawl on the move. A mode change
/// washes the sky in the new colour from the horizon up.
class EmberTheme extends MotionTheme {
  const EmberTheme();

  @override
  String get id => 'ember';
  @override
  @override
  MotionArtPreview get artPreview => MotionArtPreview.ember;

  @override
  String get name => 'Ember';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'ember-dusk',
      motionNight(
        'Ember Dusk',
        ink: const Color(0xFF0C0605),
        inkLift: const Color(0xFF1B1210),
        slate: const Color(0xFF33221E),
        brand: const Color(0xFFFF5A1F),
      ),
    ),
    PaletteSpec('ember-day', motionDay('Ember Day', ink: const Color(0xFFF3EEEA), slate: const Color(0xFFDDD2CB), brand: const Color(0xFFD9531A))),
  ];

  @override
  BackgroundSpec background(DashPalette p) => motionGround(p, amount: p.isLight ? 0.06 : 0.14);

  @override
  String get art => 'ember';
}
