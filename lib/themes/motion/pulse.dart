import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_art.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Pulse: rings of halftone dots inside a thin circle. The dots ripple out
/// faster with speed, light up around the dial as the speed rises, burst and
/// settle on a mode change, and throw sparks in HYPER.
class PulseTheme extends MotionTheme {
  const PulseTheme();

  @override
  String get id => 'pulse';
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
  MotionArt createArt() => PulseArt();
}

class _Dot {
  _Dot(this.a, this.r, this.k, this.s, this.q);
  final double a, r, s, q;
  final int k;
}

class _Spark {
  _Spark(this.x, this.y, this.vx, this.vy);
  double x, y, life = 0;
  final double vx, vy;
}

class PulseArt extends MotionArt {
  PulseArt() {
    final r = math.Random(203);
    for (var k = 1; k <= 8; k++) {
      final rr = 70.0 + k * 24, count = (2 * math.pi * rr / 26).round();
      for (var i = 0; i < count; i++) {
        _dots.add(_Dot(i / count * math.pi * 2 + (k.isOdd ? math.pi / count : 0), rr, k, 1.4 + r.nextDouble() * 3.6, r.nextDouble()));
      }
    }
  }

  final _dots = <_Dot>[];
  final _sparks = <_Spark>[];
  final _ring = List<double>.filled(9, 0);
  final _rand = math.Random(7);
  final _lit = Paint();
  final _off = Paint();
  double _phase = 0;

  static const _r = 280.0;

  /// A warm light behind the speed, between the mode badge and the
  /// figures, so neither has the glow under it.
  @override
  void paintUnder(Canvas c, ArtInput a) =>
      glowSpot(c, const Offset(640, 424), 140, tint, (a.light ? .18 : .26) + .2 * (a.regen ? 0 : power) + .2 * burst);

  @override
  void paint(Canvas c, ArtInput a, double dt) {
    final ctr = MotionLayout.center;
    final dot = tint, n = speed;
    final hyper = a.palette.hyper == accent ? 1.0 : 0.0;
    final sport = a.palette.sport == accent ? 1.0 : 0.0;
    final rot = hyper * 1 + sport * .4 + (a.reverse ? -.25 : 0);
    final wave = 1 + hyper * 1.2 + sport * .4;
    final dir = a.reverse ? -1 : 1;

    final bk = easeOut(booting(1.6));
    strokeArc(c, ctr, _r, -math.pi / 2, math.pi * 2 * bk, 2, withA(a.palette.ash, .5));
    const a0 = 135 * math.pi / 180;
    final sw = 270 * math.pi / 180 * n;
    if (n > .003) strokeArc(c, ctr, _r, a0, sw, 4, dot, glow: a.light ? 0 : 14);

    _phase += dt * (1 + n * 7) * wave * dir;
    for (var k = 1; k <= 8; k++) {
      _ring[k] += dt * rot * (k.isOdd ? 1 : -1) * (1 + n * 1.5);
    }
    final b = burst, flare = hyper;
    _lit.color = withA(dot, .95);
    for (final d in _dots) {
      final on = clampD(booting(1.6) * 10 - d.k, 0, 1);
      if (on <= 0) continue;
      final w = .55 + .45 * math.sin(d.r * .06 - _phase * 2);
      final fl = flare * n * 9 * math.max(0, math.sin(d.r * .08 - _phase * 3));
      final ang = d.a + _ring[d.k] + b * .6 * (d.k.isOdd ? 1 : -1);
      final r = d.r + b * (30 + d.k * 10) * (.5 + d.q) + fl;
      final sz = d.s * (.6 + .55 * w * (.35 + n)) * on;
      final rel = ((ang - a0) % (math.pi * 2) + math.pi * 2) % (math.pi * 2);
      final lit = rel <= sw;
      if (!lit) _off.color = withA(dot, .16 + .08 * w);
      c.drawCircle(Offset(ctr.dx + math.cos(ang) * r, ctr.dy + math.sin(ang) * r), math.max(.3, sz), lit ? _lit : _off);
    }

    if (flare * n > .2 && _rand.nextDouble() < dt * 60 * flare * n) {
      final ang = _rand.nextDouble() * math.pi * 2, v = 80 + _rand.nextDouble() * 120;
      _sparks.add(_Spark(ctr.dx + math.cos(ang) * _r, ctr.dy + math.sin(ang) * _r, math.cos(ang) * v, math.sin(ang) * v));
    }
    _sparks.removeWhere((p) {
      p
        ..life += dt
        ..x += p.vx * dt
        ..y += p.vy * dt;
      if (p.life > .8) return true;
      c.drawCircle(Offset(p.x, p.y), 2, Paint()..color = withA(dot, 1 - p.life / .8));
      return false;
    });

    if (change < 1) strokeArc(c, ctr, 60 + easeOut(change) * 360, 0, math.pi * 2, 3 * (1 - change) + .5, withA(dot, .8 * (1 - change)));
  }
}
