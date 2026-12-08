import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// A layout pack in miniature, from its own elements: shapes as drawn,
/// gauges as their tracks with a third lit, readouts and labels as bars of
/// their colour. Drawn on the palette's ink, which the card paints.
class PackPreview extends CustomPainter {
  PackPreview(this.p, this.elements, this.extra);
  final DashPalette p;
  final List<PackElement> elements;
  final Color? Function(DashPalette, String) extra;

  Color _c(String? name) => switch (name) {
        null => p.bone,
        'accent' || 'mode' => p.normal,
        'brand' => p.brand ?? p.normal,
        'diy' => p.diy,
        _ => PaletteRole.values.asNameMap()[name]?.of(p, live: p.normal) ?? extra(p, name) ?? p.bone,
      };

  void _draw(Canvas canvas, List<PackElement> list, Offset at) {
    for (final e in list) {
      final r = e.rect.shift(at);
      switch (e) {
        case PackShape(shape: 'poly', :final fill, :final stroke, :final points):
          final paint = Paint()..color = _c(fill ?? stroke);
          if (fill == null) paint..style = PaintingStyle.stroke..strokeWidth = 4;
          canvas.drawPath(Path()..addPolygon([for (final o in points) o + r.topLeft], true), paint);
        case PackShape(:final shape, :final fill, :final stroke, :final radius):
          final paint = Paint()..color = _c(fill ?? stroke);
          if (fill == null) paint..style = PaintingStyle.stroke..strokeWidth = 4;
          switch (shape) {
            case 'circle':
              canvas.drawOval(r, paint);
            case 'rrect':
              canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), paint);
            default:
              canvas.drawRect(r, paint);
          }
        case PackGauge(kind: 'path', :final track, :final points, :final thickness):
          final line = Path()..addPolygon([for (final o in points) o + r.topLeft], false);
          canvas.drawPath(line, Paint()..color = _c(track ?? 'slate')..style = PaintingStyle.stroke..strokeWidth = math.max(thickness, 8));
        case PackGauge(:final kind, :final track, :final fill, :final start, :final sweep, :final thickness):
          final t = Paint()..color = _c(track ?? 'slate');
          final f = Paint()..color = _c(fill);
          if (kind == 'arc') {
            final rr = math.max(1.0, math.min(r.width, r.height) / 2 - thickness / 2);
            final oval = Rect.fromCircle(center: r.center, radius: rr);
            t..style = PaintingStyle.stroke..strokeWidth = math.max(thickness, 8);
            f..style = PaintingStyle.stroke..strokeWidth = math.max(thickness, 8);
            canvas.drawArc(oval, start * math.pi / 180, sweep * math.pi / 180, false, t);
            canvas.drawArc(oval, start * math.pi / 180, sweep * math.pi / 180 / 3, false, f);
          } else {
            canvas.drawRect(r, t);
            canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width / 3, r.height), f);
          }
        case PackReadout(:final color) || PackLabel(:final color):
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: r.center, width: r.width * 0.7, height: r.height * 0.5), const Radius.circular(8)),
              Paint()..color = _c(color));
        case PackControl():
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), Paint()..color = p.inkLift);
        case PackPages(:final pages) when pages.isNotEmpty:
          _draw(canvas, pages.first, r.topLeft);
        default:
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1280);
    _draw(canvas, elements, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PackPreview old) => old.p != p || old.elements != elements;
}
