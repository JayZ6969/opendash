import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Terrain: ridgelines that roll toward you as you ride and rise with the
/// power. The nearer ridges take the mode's colour; a mode change sends a
/// swell through them from the middle out. They roll slowly on the move,
/// end over the figures, and sink under a veil of the ground behind the
/// speed, the battery and the range.
class TerrainTheme extends MotionTheme {
  const TerrainTheme();

  @override
  String get id => 'terrain';
  @override
  MotionArtPreview get artPreview => MotionArtPreview.terrain;

  @override
  String get name => 'Terrain';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'terrain',
      motionNight(
        'Terrain',
        ink: const Color(0xFF0A0A0A),
        inkLift: const Color(0xFF171717),
        slate: const Color(0xFF292929),
        brand: const Color(0xFFB8C7DA),
      ),
    ),
    PaletteSpec(
      'terrain-light',
      motionDay('Terrain Light', ink: const Color(0xFFF1EFEA), slate: const Color(0xFFD8D5CE), brand: const Color(0xFF2F5FC8)),
    ),
  ];

  // A plain ground: each ridge hides the ones behind it with the ground's
  // own colour.
  @override
  BackgroundSpec background(DashPalette p) => BackgroundSpec.solid(p.ink);

  @override
  String get art => 'terrain';
}
