import 'package:flutter/widgets.dart';

import '../../engine/theme_api.dart';

/// Apex in miniature: the power segments, the speed block, the brand bar
/// under it and the mode badge with the battery segments.
class ApexPreview extends CustomPainter {
  ApexPreview(this.p);
  final DashPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 190);
    // Apex's own orange, burnt on a light ground.
    final brand = p.brand ?? (p.isLight ? const Color(0xFFA54700) : const Color(0xFFFF6600));
    for (var i = 0; i < 14; i++) {
      canvas.drawRect(Rect.fromLTWH(12 + i * 12, 14, 8, 10), Paint()..color = i < 9 ? (i < 6 ? p.bone : brand) : p.slate);
    }
    canvas.drawRect(const Rect.fromLTWH(30, 36, 50, 46), Paint()..color = p.bone);
    canvas.drawRect(const Rect.fromLTWH(12, 88, 96, 4), Paint()..color = brand);
    final badge = Path()
      ..moveTo(120, 36)
      ..lineTo(178, 36)
      ..lineTo(172, 54)
      ..lineTo(114, 54)
      ..close();
    canvas.drawPath(badge, Paint()..color = p.normal);
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(116 + i * 12, 64, 8, 8), Paint()..color = i < 4 ? p.bone : p.slate);
    }
  }

  @override
  bool shouldRepaint(ApexPreview old) => old.p != p;
}
