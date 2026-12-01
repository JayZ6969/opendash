import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// Constant tri-color slanted emblem (`///O` for Ola) with zero-gap flush stripes.
class CockpitEmblem extends StatelessWidget {
  const CockpitEmblem({super.key, required this.bone, this.scale = 1.0});
  final Color bone;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(86 * scale, 28 * scale),
      painter: _CockpitEmblemPainter(bone: bone),
    );
  }
}

class _CockpitEmblemPainter extends CustomPainter {
  const _CockpitEmblemPainter({required this.bone});
  final Color bone;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 86.0;
    final sy = size.height / 28.0;
    canvas.save();
    canvas.scale(sx, sy);

    const h = 28.0;
    const slant = 15.0;
    const w = 13.0;

    void stripe(double x0, Color c) {
      final p = Path()
        ..moveTo(x0, 0)
        ..lineTo(x0 + slant, h)
        ..lineTo(x0 + slant + w, h)
        ..lineTo(x0 + w, 0)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    // Three flush edge-to-edge left-slanted stripes (\)
    stripe(0, const Color(0xFF29B6F6));
    stripe(13, const Color(0xFF0265C2));
    stripe(26, const Color(0xFFE11D48));

    // Flush left-slanted geometric 'O' touching the red stripe edge-to-edge (using evenOdd fill)
    const ox = 39.0;
    const ow = 30.0;
    const padX = 8.0;
    const padY = 6.5;
    final innerSlant = slant * ((h - 2 * padY) / h);
    final ixTop = ox + padX + (slant * padY / h);
    final ixBot = ixTop + innerSlant;
    final iw = ow - 2 * padX;

    final oPath = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(ox, 0)
      ..lineTo(ox + slant, h)
      ..lineTo(ox + slant + ow, h)
      ..lineTo(ox + ow, 0)
      ..close()
      ..moveTo(ixTop, padY)
      ..lineTo(ixBot, h - padY)
      ..lineTo(ixBot + iw, h - padY)
      ..lineTo(ixTop + iw, padY)
      ..close();

    canvas.drawPath(oPath, Paint()..color = bone);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CockpitEmblemPainter old) => old.bone != bone;
}

/// Chakra Petch, the theme's one face (Bold, OFL), with even figures.
abstract final class CockpitType {
  static const family = 'Chakra Petch';

  static TextStyle style(double size, Color color, {double? height, double spacing = 0}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: height,
        letterSpacing: spacing,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// The charge in slanted segments, filled in [color]: the theme gives it
/// the level's colour, so a low battery reads the same as its number.
class CockpitSegmentedBar extends StatelessWidget {
  const CockpitSegmentedBar({super.key, required this.soc, required this.color, required this.p, this.segments = 6});

  final int? soc;
  final Color color;
  final DashPalette p;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final filled = soc == null ? 0 : ((soc! / 100.0) * segments).ceil().clamp(0, segments);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < segments; i++) ...[
          Transform(
            transform: Matrix4.skewX(-0.48),
            child: Container(width: 19, height: 8, color: i < filled ? color : p.bone.withValues(alpha: 0.18)),
          ),
          if (i < segments - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

/// Wraps a glyph with a pointer-reactive glow without intercepting parent taps.
class CockpitPressGlow extends StatefulWidget {
  const CockpitPressGlow({
    super.key,
    required this.glowColor,
    this.active = false,
    required this.builder,
  });

  final Color glowColor;
  final bool active;
  final Widget Function(BuildContext context, bool pressed) builder;

  @override
  State<CockpitPressGlow> createState() => _CockpitPressGlowState();
}

class _CockpitPressGlowState extends State<CockpitPressGlow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: widget.builder(context, _pressed),
    );
  }
}

/// Automotive HUD trunk-open cutout icon with light rays.
class CockpitTrunkGlyph extends StatelessWidget {
  const CockpitTrunkGlyph({super.key, required this.color, this.size = 40});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _TrunkPainter(color),
    );
  }
}

class _TrunkPainter extends CustomPainter {
  const _TrunkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 32.0;
    final sy = size.height / 32.0;
    canvas.save();
    canvas.scale(sx, sy);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Scooter / car rear silhouette
    final body = Path()
      ..moveTo(4, 22)
      ..lineTo(4, 16)
      ..quadraticBezierTo(4, 13, 8, 12)
      ..lineTo(14, 12)
      ..lineTo(19, 16)
      ..lineTo(27, 16)
      ..quadraticBezierTo(29, 16, 29, 19)
      ..lineTo(29, 22)
      ..close();
    canvas.drawPath(body, stroke);

    // Wheels
    canvas.drawCircle(const Offset(9.5, 23.5), 2.5, stroke);
    canvas.drawCircle(const Offset(24.0, 23.5), 2.5, stroke);

    // Lifted trunk lid cutout
    canvas.drawLine(const Offset(19, 16), const Offset(26, 8.5), stroke..strokeWidth = 2.3);

    // Light rays coming out of trunk cutout
    final ray = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(22.5, 13.0), const Offset(25.5, 11.5), ray);
    canvas.drawLine(const Offset(23.5, 15.0), const Offset(27.5, 14.0), ray);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TrunkPainter old) => old.color != color;
}

/// Thin-stroke 4-square App Drawer glyph matching our prototype build.
class CockpitAppsGlyph extends StatelessWidget {
  const CockpitAppsGlyph({super.key, required this.color, this.size = 38});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _AppsPainter(color));
}

class _AppsPainter extends CustomPainter {
  const _AppsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final rect in const [
      Rect.fromLTWH(3, 3, 7, 7),
      Rect.fromLTWH(14, 3, 7, 7),
      Rect.fromLTWH(3, 14, 7, 7),
      Rect.fromLTWH(14, 14, 7, 7),
    ]) {
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(1.8));
      canvas.drawRRect(rr, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AppsPainter old) => old.color != color;
}
