
import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Blades: mirrored banks of glass blades lean in toward the dial and
/// reflect in a dark floor. They light from the dial out with speed (from
/// the outside in when reversing), flip over one by one on a mode change
/// (quicker and dimmer on the move) and sweep on with core's entrance. A
/// sheen runs along them at a stop; on the move it slows and fades. Behind
/// the battery and the range they sink under a veil of the ground.
class BladesTheme extends MotionTheme {
  const BladesTheme();

  @override
  String get id => 'blades';
  @override
  MotionArtPreview get artPreview => MotionArtPreview.blades;

  @override
  String get name => 'Blades';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'blades',
      motionNight(
        'Blades',
        ink: const Color(0xFF080809),
        inkLift: const Color(0xFF161618),
        slate: const Color(0xFF28282C),
        brand: const Color(0xFFFFFFFF),
      ),
    ),
    PaletteSpec(
      'blades-light',
      motionDay('Blades Light', ink: const Color(0xFFF2F3F5), slate: const Color(0xFFD5D7DB), brand: const Color(0xFF1B1D21)),
    ),
  ];

  @override
  BackgroundSpec background(DashPalette p) => motionGround(p, amount: p.isLight ? 0.0 : 0.06);

  @override
  String get art => 'blades';
}
