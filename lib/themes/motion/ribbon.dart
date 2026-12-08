import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Ribbon: strands of light arch over the dash from one end of the floor to
/// the other. The arch fills from the left as the speed rises, a bright head
/// leading it; the strands sway with power (gently on the move), and a
/// ripple runs along them on a mode change. Where the arch passes behind
/// the battery and the range it sinks under a veil of the ground.
class RibbonTheme extends MotionTheme {
  const RibbonTheme();

  @override
  String get id => 'ribbon';
  @override
  MotionArtPreview get artPreview => MotionArtPreview.ribbon;

  @override
  String get name => 'Ribbon';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'ribbon',
      motionNight(
        'Ribbon',
        ink: const Color(0xFF0B0806),
        inkLift: const Color(0xFF1A1512),
        slate: const Color(0xFF2E2620),
        brand: const Color(0xFFFF9A3C),
      ),
    ),
    PaletteSpec(
      'ribbon-light',
      motionDay('Ribbon Light', ink: const Color(0xFFF4F0E8), slate: const Color(0xFFDCD3C4), brand: const Color(0xFFA8681C)),
    ),
  ];

  @override
  BackgroundSpec background(DashPalette p) => motionGround(p, amount: p.isLight ? 0.06 : 0.12);

  @override
  String get art => 'ribbon';
}
