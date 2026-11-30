import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'motion_art.dart';
import 'motion_theme.dart';
import 'palettes.dart';

/// Blades: mirrored banks of glass blades lean in toward the dial and
/// reflect in a dark floor. They light from the dial out with speed (from
/// the outside in when reversing), flip over one by one on a mode change and
/// sweep on at start-up.
class BladesTheme extends MotionTheme {
  const BladesTheme();

  @override
  String get id => 'blades';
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
  MotionArt createArt() => BladesArt();
}

class BladesArt extends MotionArt {
  double _sheen = 0, _strobe = 0;

  static const _n = 9;
  static const _dial = 196.0;

  /// The left bank, inner blade first, around the dial's middle.
  static List<List<Offset>> _geom(double lean) {
    final out = <List<Offset>>[];
    final yc = MotionLayout.center.dy;
    var x = MotionLayout.center.dx - _dial - 24;
    for (var i = 0; i < _n; i++) {
      final d = i / (_n - 1), h = 90 + 140 * d, w = 30 + 40 * d, gap = 10 + 8 * d;
      final x1 = x, x0 = x - w, yt = yc - h / 2, yb = yc + h / 2, l2 = h * lean;
      out.add([Offset(x0, yt), Offset(x1, yt + h * .05), Offset(x1 + l2, yb), Offset(x0 + l2, yb - h * .03)]);
      x = x0 - gap;
    }
    return out;
  }

  @override
  void paint(Canvas c, ArtInput a, double dt) {
    final p = a.palette, ctr = MotionLayout.center, n = speed;
    final hyper = p.hyper == accent ? 1.0 : 0.0, sport = p.sport == accent ? 1.0 : 0.0;
    final lean = .22 + sport * .08 + hyper * .15 + (a.regen ? 0 : power) * .08;
    final blades = _geom(lean);
    final edge = p.bone;
    _sheen += dt * (.4 + n * 3) * (1 + sport * .7 + hyper * 1.8);
    _strobe += dt * 6 * hyper;

    var lit = n * _n;
    if (boot < 1.8) {
      final bk = booting(1.8);
      lit = math.max(lit * bk, _n * math.sin(math.pi * math.min(1, bk * 1.25)));
    }
    final flipping = change < 1.2;

    void blade(List<Offset> pts, int i, bool refl) {
      final j = a.reverse ? _n - 1 - i : i;
      final on = j < lit, part = clampD(lit - j, 0, 1);
      var col = accent;
      var scx = 1.0, flash = 0.0;
      if (flipping) {
        final f = clampD((change - i * .06) / .42, 0, 1);
        scx = math.cos(math.pi * f).abs();
        col = f < .5 ? previous : accent;
        flash = math.sin(math.pi * f);
      }
      // The outer blades lie behind the battery and the range: quieter.
      final quiet = i >= 4 ? .5 : 1.0;
      final bx = (pts[0].dx + pts[2].dx) / 2;
      final pp = [for (final o in pts) Offset(bx + (o.dx - bx) * math.max(.04, scx), o.dy)];
      final sh = math.exp(-math.pow(i - (_sheen % 13) + 2, 2) / 1.6);
      final st = hyper > 0 ? math.exp(-math.pow(i - (_strobe % 14) + 2, 2) / .8) : 0.0;
      final a1 = (on ? .5 * part + .08 : .07) * quiet, a2 = (on ? .12 * part + .02 : .02) * quiet;
      final shape = polyPath(pp);
      c.drawPath(
        shape,
        Paint()..shader = ui.Gradient.linear(pp[0], pp[2], [withA(col, a1 + sh * .18 * quiet + flash * .4), withA(col, a2 + flash * .1)]),
      );
      if (st > .02) c.drawPath(shape, Paint()..color = withA(const Color(0xFFFFFFFF), st * .4 * quiet));
      c.drawLine(
        pp[0],
        pp[3],
        Paint()
          ..strokeWidth = on ? 2.6 : 1.6
          ..color = withA(col, (on ? .6 + .4 * part : .3 + flash * .6) * quiet),
      );
      c.drawPath(
        Path()
          ..moveTo(pp[0].dx, pp[0].dy)
          ..lineTo(pp[1].dx, pp[1].dy)
          ..lineTo(pp[2].dx, pp[2].dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = withA(edge, (on ? .25 : .1) * quiet),
      );
    }

    void bank(bool refl) {
      for (var i = _n - 1; i >= 0; i--) {
        blade(blades[i], i, refl);
        blade([for (final o in blades[i]) Offset(1280 - o.dx, o.dy)], i, refl);
      }
    }

    // The reflection, faint, in the floor under the banks.
    final floor = ctr.dy + 120;
    c.save();
    c.clipRect(Rect.fromLTRB(0, floor, 1280, floor + 70));
    c.translate(0, floor * 2);
    c.scale(1, -1);
    bank(true);
    c.restore();
    c.drawRect(
      Rect.fromLTWH(0, floor, 1280, 1.5),
      Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(1280, 0), [withA(edge, 0), withA(edge, .22), withA(edge, 0)], [0, .5, 1]),
    );
    bank(false);

    if (flipping) {
      strokeArc(c, ctr, _dial + easeOut(change / .9) * 480, 0, math.pi * 2, 4 * (1 - change / 1.2) + .5, withA(accent, .7 * (1 - change / 1.2)));
    }
    final bk = easeOut(booting(1.8));
    strokeArc(c, ctr, _dial, -math.pi / 2, math.pi * 2 * bk, 2, withA(tint, .8));
    strokeArc(c, ctr, _dial - 14, 0, math.pi * 2, 1, withA(edge, .14));
    // Power along the dial's foot.
    final pw = a.regen ? 0.0 : power;
    strokeArc(c, ctr, _dial - 14, math.pi / 2 + .9, -1.8, 2, withA(edge, .12));
    if (pw > .005) strokeArc(c, ctr, _dial - 14, math.pi / 2 + .9, -1.8 * pw, 3, tint);
  }
}
