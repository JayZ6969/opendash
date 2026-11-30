import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_art.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Terrain: ridgelines that roll toward you as you ride and rise with the
/// power. The nearer ridges take the mode's colour; a mode change sends a
/// swell through them from the middle out.
class TerrainTheme extends MotionTheme {
  const TerrainTheme();

  @override
  String get id => 'terrain';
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
  MotionArt createArt() => TerrainArt();
}

class TerrainArt extends MotionArt {
  double _travel = 0;

  static const _lines = 15;
  static const _top = 404.0, _bottom = 560.0;

  double _height(double x, double row, double t) {
    final u = x / 1280;
    // Peaks gather toward the middle, as in a range seen head on.
    final env = .15 + .85 * math.exp(-math.pow((u - .5) / .36, 2));
    final k = row * 1.9 + t;
    final h = math.sin(u * 7 + k) + math.sin(u * 13 - k * .8) * .6 + math.sin(u * 29 + k * .5) * .3 + math.sin(u * 67 - k * 1.1) * .12;
    // Sharp peaks over flat valleys.
    return env * math.pow(clampD((h + .3) / 2.2, 0, 1), 2.2).toDouble();
  }

  @override
  void paint(Canvas c, ArtInput a, double dt) {
    final p = a.palette, n = speed;
    _travel += dt * (.15 + n * 2.2) * (a.reverse ? -1 : 1);
    final lift = .7 + (a.regen ? 0 : power) * .8 + burst * .6;
    final bk = easeOut(booting(1.6));
    final fill = Paint()..color = p.ink;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final step = (_bottom - _top) / (_lines - 1);
    for (var i = 0; i < _lines; i++) {
      final near = i / (_lines - 1);
      final y0 = _top + i * step;
      final amp = (36 + 104 * near) * lift * bk;
      final path = Path()..moveTo(0, y0);
      for (var x = 0.0; x <= 1280; x += 10) {
        path.lineTo(x, y0 - amp * _height(x, i.toDouble(), _travel));
      }
      // Hide the ridges behind with the ground's colour.
      final body = Path.from(path)
        ..lineTo(1280, y0 + step)
        ..lineTo(0, y0 + step)
        ..close();
      c.drawPath(body, fill);
      final coloured = near > .45;
      stroke
        ..strokeWidth = coloured ? 1.8 : 1.2
        ..color = coloured ? withA(tint, .45 + .55 * near) : withA(p.ash, .35 + .4 * near);
      c.drawPath(path, stroke);
    }
  }
}
