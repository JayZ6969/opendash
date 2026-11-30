import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_art.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Ribbon: strands of light arch over the dash from one end of the floor to
/// the other. The arch fills from the left as the speed rises, a bright head
/// leading it; the strands sway with power, and a ripple runs along them on
/// a mode change.
class RibbonTheme extends MotionTheme {
  const RibbonTheme();

  @override
  String get id => 'ribbon';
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
  MotionArt createArt() => RibbonArt();
}

class RibbonArt extends MotionArt {
  double _phase = 0;

  static const _base = Offset(640, 604);
  static const _strands = 5;

  Offset _at(double theta, int k, double sway) {
    final rx = 552.0 - k * 9 + sway * math.sin(theta * 3 + _phase + k) * 6;
    final ry = 444.0 - k * 12 + sway * math.cos(theta * 2 - _phase * 1.3 + k * .7) * 8;
    final ripple = change < 1.4 ? math.sin(theta * 10 - change * 14) * 10 * (1 - change / 1.4) : 0.0;
    return Offset(_base.dx + math.cos(theta) * (rx + ripple), _base.dy - math.sin(theta) * (ry + ripple));
  }

  Path _strand(int k, double from, double to, double sway) {
    const steps = 72;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final th = from + (to - from) * i / steps;
      final o = _at(th, k, sway);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path;
  }

  /// The glow at the head, faded out as it passes over the mode badge.
  @override
  void paintUnder(Canvas c, ArtInput a) {
    final head = _at(math.pi - math.pi * math.max(.02, speed), 0, 1);
    final away = clampD(((head - clearField.center).distance - 250) / 80, 0, 1);
    glowSpot(c, head, 90 + 40 * power, tint, (a.light ? .22 : .35) * away);
  }

  @override
  void paint(Canvas c, ArtInput a, double dt) {
    final p = a.palette, n = speed;
    final sway = .6 + (a.regen ? 0 : power) * 2;
    _phase += dt * (.6 + n * 2.4);
    final draw = easeOut(booting(1.6));
    final end = math.pi - math.pi * draw;
    final head = math.pi - math.pi * n;

    // The floor and the faint strands.
    c.drawLine(Offset(_base.dx - 600, _base.dy), Offset(_base.dx + 600, _base.dy), Paint()..color = withA(p.ash, .25));
    for (var k = 0; k < _strands; k++) {
      c.drawPath(
        _strand(k, math.pi, end, sway),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = withA(tint, .22 - k * .02),
      );
    }
    // The lit run, thickest at the head.
    if (n > .005) {
      for (var k = 0; k < _strands; k++) {
        final glow = !a.light && k == 0;
        final path = _strand(k, math.pi, math.max(head, end), sway);
        if (glow) {
          c.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7
              ..color = withA(tint, .35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = k == 0 ? 3 : 1.6
            ..color = withA(tint, k == 0 ? 1 : .7 - k * .1),
        );
      }
      final h = _at(head, 0, sway);
      c.drawCircle(h, 5, Paint()..color = withA(p.isLight ? tint : const Color(0xFFFFFFFF), .95));
    }
    // Where the arch meets the floor, a short reflection.
    for (final x in [-1.0, 1.0]) {
      final foot = _at(x < 0 ? math.pi : 0, 0, sway);
      c.drawLine(
        foot,
        foot + const Offset(0, 30),
        Paint()
          ..strokeWidth = 2
          ..color = withA(tint, x < 0 && n > .005 ? .4 : .12),
      );
    }
  }
}
