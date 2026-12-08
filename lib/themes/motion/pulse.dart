import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Pulse: rings of halftone dots inside a thin circle. The dots light up
/// around the dial as the speed rises, ripple and turn at a stop (faster in
/// SPORT and HYPER), slow to a steady gauge on the move, and burst and
/// settle on a mode change.
class PulseTheme extends MotionTheme {
  const PulseTheme();

  @override
  String get id => 'pulse';
  @override
  @override
  MotionArtPreview get artPreview => MotionArtPreview.pulse;

  @override
  String get name => 'Pulse';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'pulse',
      motionNight(
        'Pulse',
        ink: const Color(0xFF070707),
        inkLift: const Color(0xFF161514),
        slate: const Color(0xFF2A2724),
        brand: const Color(0xFFFFA95C),
      ),
    ),
    PaletteSpec(
      'pulse-light',
      motionDay('Pulse Light', ink: const Color(0xFFF2F1EE), slate: const Color(0xFFD8D4CE), brand: const Color(0xFF111111)),
    ),
  ];

  @override
  BackgroundSpec background(DashPalette p) => motionGround(p, amount: p.isLight ? 0.0 : 0.12);

  @override
  String get art => 'pulse';
}
