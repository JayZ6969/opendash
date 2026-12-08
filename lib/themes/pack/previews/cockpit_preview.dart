import 'package:flutter/widgets.dart';

import '../../engine/theme_api.dart';

/// Cockpit in miniature: the twin chevrons, speed filling the left and
/// power the right, the mark over a big number, the mode word under it,
/// battery and range along the bottom.
class CockpitPreview extends CustomPainter {
  CockpitPreview(this.p);
  final DashPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 190);
    final accent = p.normal;
    final line = Paint()
      ..color = p.bone.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.miter;
    void chevron(bool left, double fill) {
      double x(double v) => left ? v : 190 - v;
      final outer = [Offset(x(60), 100), Offset(x(34), 56), Offset(x(60), 12)];
      final inner = [Offset(x(74), 100), Offset(x(48), 56), Offset(x(74), 12)];
      final band = Path()..addPolygon([...outer, ...inner.reversed], true);
      canvas.drawPath(band, Paint()..color = p.slate.withValues(alpha: 0.35));
      // The lower [fill] of the band, in the accent.
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 100 - 88 * fill, 190, 100));
      canvas.drawPath(band, Paint()..color = accent);
      canvas.restore();
      canvas.drawPath(Path()..addPolygon(outer, false), line);
      canvas.drawPath(Path()..addPolygon(inner, false), line);
    }

    chevron(true, 0.45);
    chevron(false, 0.3);
    for (var i = 0; i < 3; i++) {
      final x = 84.0 + i * 8;
      canvas.drawPath(
        Path()..addPolygon([Offset(x + 3, 14), Offset(x + 8, 14), Offset(x + 5, 21), Offset(x, 21)], true),
        Paint()..color = accent.withValues(alpha: 1 - i * 0.27),
      );
    }
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(78, 30, 34, 30), const Radius.circular(3)), Paint()..color = p.bone);
    canvas.drawRect(const Rect.fromLTWH(84, 84, 22, 4), Paint()..color = accent);
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(8 + i * 6, 104, 4, 2), Paint()..color = i < 4 ? p.bone : p.slate);
    }
    canvas.drawRect(const Rect.fromLTWH(40, 102, 10, 6), Paint()..color = p.bone);
    canvas.drawRect(const Rect.fromLTWH(170, 102, 12, 6), Paint()..color = p.bone);
  }

  @override
  bool shouldRepaint(CockpitPreview old) => old.p != p;
}
