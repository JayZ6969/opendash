import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_art.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Warp: stars stream out from behind the dial and stretch into streaks as
/// the speed rises; the dial's arc fills with the speed, and a mode change
/// throws a ring of light outward.
class WarpTheme extends MotionTheme {
  const WarpTheme();

  @override
  String get id => 'warp';
  @override
  String get name => 'Warp';

  @override
  List<PaletteSpec> get palettes => [
    PaletteSpec(
      'warp',
      motionNight(
        'Warp',
        ink: const Color(0xFF05070D),
        inkLift: const Color(0xFF111522),
        slate: const Color(0xFF232A3C),
        brand: const Color(0xFF8AB4FF),
      ),
    ),
    PaletteSpec('warp-light', motionDay('Warp Light', ink: const Color(0xFFF0F3F8), slate: const Color(0xFFD3DAE6), brand: const Color(0xFF1F5FD6))),
  ];

  @override
  BackgroundSpec background(DashPalette p) =>
      motionGround(p, amount: p.isLight ? 0.05 : 0.10, begin: Alignment.bottomCenter, end: Alignment.topCenter);

  @override
  MotionArt createArt() => WarpArt();
}

class _Star {
  _Star(this.angle, this.z, this.w);
  double angle, z;
  final double w;
}

class WarpArt extends MotionArt {
  WarpArt() {
    for (var i = 0; i < 150; i++) {
      _stars.add(_Star(_rand.nextDouble() * math.pi * 2, _rand.nextDouble(), .6 + _rand.nextDouble() * 1.4));
    }
  }

  final _rand = math.Random(11);
  final _stars = <_Star>[];
  final _line = Paint()..strokeCap = StrokeCap.round;

  static const _dial = 200.0;

  /// The light behind the dial, low enough to stay off the mode badge.
  @override
  void paintUnder(Canvas c, ArtInput a) => glowSpot(
    c,
    MotionLayout.center + const Offset(0, 100),
    184,
    tint,
    (a.light ? .14 : .24) + .14 * (a.regen ? 0 : power) + .2 * burst,
  );

  @override
  void paint(Canvas c, ArtInput a, double dt) {
    final ctr = MotionLayout.center, n = speed;
    final dir = a.reverse ? -1.0 : 1.0;
    final v = (.06 + n * .9) * dir;
    final star = a.light ? a.palette.bone : const Color(0xFFFFFFFF);
    final bk = booting(1.2);
    for (final s in _stars) {
      s.z += dt * v * (.4 + s.z);
      if (s.z > 1 || s.z < 0) {
        s
          ..z = dir > 0 ? 0 : 1
          ..angle = _rand.nextDouble() * math.pi * 2;
      }
      // From just outside the dial to past the corners.
      final r0 = _dial + 20 + s.z * s.z * 700;
      final len = 4 + n * 140 * s.z;
      final dx = math.cos(s.angle), dy = math.sin(s.angle);
      final p0 = Offset(ctr.dx + dx * r0, ctr.dy + dy * r0);
      final p1 = Offset(ctr.dx + dx * (r0 + len), ctr.dy + dy * (r0 + len));
      final mix = s.z * .7;
      _line
        ..strokeWidth = s.w * (.6 + s.z)
        ..color = withA(Color.lerp(tint, star, mix)!, (.25 + .6 * s.z) * bk);
      c.drawLine(p0, p1, _line);
    }
    // The dial: a hairline, and the speed's arc.
    strokeArc(c, ctr, _dial, 0, math.pi * 2, 1.5, withA(tint, .35));
    const a0 = 135 * math.pi / 180;
    if (n > .003) strokeArc(c, ctr, _dial + 12, a0, 270 * math.pi / 180 * n, 6, tint, glow: a.light ? 0 : 14);
    if (change < 1) strokeArc(c, ctr, _dial + easeOut(change) * 520, 0, math.pi * 2, 3 * (1 - change) + .5, withA(accent, .7 * (1 - change)));
  }
}
