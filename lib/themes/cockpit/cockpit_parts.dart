import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// Cockpit's mark: three slanted bars in one colour (the live accent),
/// fading from the left. Palette roles only, no livery.
class CockpitEmblem extends StatelessWidget {
  const CockpitEmblem({super.key, required this.color, this.scale = 1.0});
  final Color color;
  final double scale;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(86 * scale, 28 * scale), painter: _CockpitEmblemPainter(color));
}

class _CockpitEmblemPainter extends CustomPainter {
  const _CockpitEmblemPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 86.0, size.height / 28.0);
    const h = 28.0, slant = 15.0, w = 16.0, gap = 7.0;
    const alphas = [1.0, 0.7, 0.45];
    for (var i = 0; i < alphas.length; i++) {
      final x0 = i * (w + gap) + 2;
      canvas.drawPath(
        Path()
          ..moveTo(x0, 0)
          ..lineTo(x0 + slant, h)
          ..lineTo(x0 + slant + w, h)
          ..lineTo(x0 + w, 0)
          ..close(),
        Paint()..color = color.withValues(alpha: alphas[i]),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CockpitEmblemPainter old) => old.color != color;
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
