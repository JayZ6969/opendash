import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

enum MotionArtPreview { pulse, ember }

/// A Motion theme in miniature: its art around the speed, the mode word
/// over it, battery and range either side, the figures and the keys below.
class MotionPreview extends CustomPainter {
  MotionPreview(this.p, this.art);
  final DashPalette p;
  final MotionArtPreview art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 190);
    final brand = p.brand ?? p.normal;
    const c = Offset(95, 50);
    switch (art) {
      case MotionArtPreview.pulse:
        canvas.drawCircle(c, 40, Paint()..color = p.slate..style = PaintingStyle.stroke..strokeWidth = 1);
        canvas.drawArc(Rect.fromCircle(center: c, radius: 40), math.pi * 0.75, math.pi * 0.9, false,
            Paint()..color = brand..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round);
        for (final r in const [26.0, 32.0, 36.0]) {
          for (var i = 0; i < 18; i++) {
            final a = i / 18 * math.pi * 2;
            final lit = a > math.pi * 0.75 && a < math.pi * 1.65;
            final at = c + Offset(math.cos(a), math.sin(a)) * r;
            // The mode word keeps a clear field, as on the dash.
            if (at.dy < 26 && (at.dx - c.dx).abs() < 18) continue;
            canvas.drawCircle(at, 1.1, Paint()..color = (lit ? brand : p.ash).withValues(alpha: lit ? 0.9 : 0.35));
          }
        }
      case MotionArtPreview.ember:
        final capsule = RRect.fromRectAndRadius(Rect.fromCenter(center: c + const Offset(0, 4), width: 76, height: 40), const Radius.circular(20));
        canvas.save();
        canvas.clipRRect(capsule);
        canvas.drawRect(capsule.outerRect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [brand.withValues(alpha: 0.05), brand.withValues(alpha: 0.45), p.ink]).createShader(capsule.outerRect));
        canvas.drawLine(Offset(c.dx, 62), Offset(c.dx - 30, 76), Paint()..color = brand.withValues(alpha: 0.6)..strokeWidth = 1);
        canvas.drawLine(Offset(c.dx, 62), Offset(c.dx + 30, 76), Paint()..color = brand.withValues(alpha: 0.6)..strokeWidth = 1);
        canvas.restore();
        canvas.drawRRect(capsule, Paint()..color = brand..style = PaintingStyle.stroke..strokeWidth = 1.5);
        for (var i = 0; i < 14; i++) {
          final x = 60.0 + i * 5;
          canvas.drawLine(Offset(x, 26), Offset(x, 22), Paint()..color = (i < 8 ? brand : p.slate)..strokeWidth = 1.2);
        }
    }
    canvas.drawRect(const Rect.fromLTWH(84, 15, 22, 3), Paint()..color = p.normal);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(80, 38, 30, 24), const Radius.circular(3)), Paint()..color = p.bone);
    for (final x in const [14.0, 158.0]) {
      canvas.drawRect(Rect.fromLTWH(x, 42, 18, 10), Paint()..color = p.bone);
      canvas.drawRect(Rect.fromLTWH(x, 56, 18, 2), Paint()..color = p.ash);
    }
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(Rect.fromLTWH(26 + i * 38, 84, 20, 4), Paint()..color = p.bone.withValues(alpha: 0.8));
    }
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8, 96, 64, 12), const Radius.circular(4)), Paint()..color = p.inkLift);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(76 + i * 27, 96, 24, 12), const Radius.circular(4)), Paint()..color = p.inkLift);
    }
  }

  @override
  bool shouldRepaint(MotionPreview old) => old.p != p || old.art != art;
}
