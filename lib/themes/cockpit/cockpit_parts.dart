import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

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

/// Segmented segmented `0 [||||||] 1` battery bar.
class CockpitSegmentedBar extends StatelessWidget {
  const CockpitSegmentedBar({
    super.key,
    required this.soc,
    required this.p,
    this.segments = 6,
  });

  final int? soc;
  final DashPalette p;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final filled = soc == null ? 0 : ((soc! / 100.0) * segments).round().clamp(0, segments);
    final low = soc != null && soc! <= 20;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.battery_charging_full_rounded, size: 20, color: low ? p.critical : p.bone),
        const SizedBox(width: 4),
        Text('0', style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 18, color: p.ash, fontWeight: FontWeight.w600)),
        const SizedBox(width: 6),
        for (int i = 0; i < segments; i++) ...[
          Transform(
            transform: Matrix4.skewX(-0.48),
            child: Container(
              width: 19,
              height: 7,
              color: i < filled ? (low ? p.critical : p.bone) : p.bone.withValues(alpha: 0.18),
            ),
          ),
          if (i < segments - 1) const SizedBox(width: 4),
        ],
        const SizedBox(width: 6),
        Text('1', style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 18, color: p.ash, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// Segmented bottom-right `[blue — white — red]` thermal indicator bar.
class CockpitThermalBar extends StatelessWidget {
  const CockpitThermalBar({
    super.key,
    required this.tempText,
    required this.tempUnit,
    required this.level,
    required this.p,
  });

  final String? tempText;
  final String tempUnit;
  final Level level;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final color = levelColor(level, p, p.bone);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          tempText == null ? '— $tempUnit' : '$tempText $tempUnit',
          style: TextStyle(
            fontFamily: 'Chakra Petch',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 16),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _seg(const Color(0xFF38BDF8)),
                const SizedBox(width: 4),
                _seg(p.bone),
                const SizedBox(width: 4),
                _seg(p.critical),
                const SizedBox(width: 6),
                Icon(Icons.thermostat_rounded, size: 20, color: p.ash),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _seg(Color c) => Transform(
        transform: Matrix4.skewX(-0.48),
        child: Container(width: 24, height: 6, color: c),
      );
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

/// Thin-stroke automotive Settings gear glyph matching our prototype build.
class CockpitSettingsGlyph extends StatelessWidget {
  const CockpitSettingsGlyph({super.key, required this.color, this.size = 40});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SettingsPainter(color));
}

class _SettingsPainter extends CustomPainter {
  const _SettingsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final glow = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(const Offset(12, 12), 3.4, glow);
    canvas.drawCircle(const Offset(12, 12), 3.4, p);
    // 8-tooth gear outline
    const teeth = 8;
    final path = Path();
    for (int i = 0; i < teeth; i++) {
      final a0 = (i * 2 * 3.1415926535 / teeth) - 0.18;
      final a1 = (i * 2 * 3.1415926535 / teeth) + 0.18;
      final a2 = ((i + 0.5) * 2 * 3.1415926535 / teeth) - 0.16;
      final a3 = ((i + 0.5) * 2 * 3.1415926535 / teeth) + 0.16;
      const rOut = 10.2;
      const rIn = 7.4;
      final p0 = Offset(12 + rOut * _cos(a0), 12 + rOut * _sin(a0));
      final p1 = Offset(12 + rOut * _cos(a1), 12 + rOut * _sin(a1));
      final p2 = Offset(12 + rIn * _cos(a2), 12 + rIn * _sin(a2));
      final p3 = Offset(12 + rIn * _cos(a3), 12 + rIn * _sin(a3));
      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      } else {
        path.lineTo(p0.dx, p0.dy);
      }
      path.lineTo(p1.dx, p1.dy);
      path.lineTo(p2.dx, p2.dy);
      path.lineTo(p3.dx, p3.dy);
    }
    path.close();
    canvas.drawPath(path, glow);
    canvas.drawPath(path, p);
    canvas.restore();
  }

  static double _cos(double a) => _taylorCos(a);
  static double _sin(double a) => _taylorCos(a - 1.5707963268);
  static double _taylorCos(double x) {
    // Wrap to [-pi, pi]
    const pi = 3.141592653589793;
    while (x > pi) {
      x -= 2 * pi;
    }
    while (x < -pi) {
      x += 2 * pi;
    }
    final x2 = x * x;
    return 1 - x2 / 2 + (x2 * x2) / 24 - (x2 * x2 * x2) / 720;
  }

  @override
  bool shouldRepaint(covariant _SettingsPainter old) => old.color != color;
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

/// Thin-stroke Lock glyph matching our Cockpit button design language.
class CockpitLockGlyph extends StatelessWidget {
  const CockpitLockGlyph({super.key, required this.color, this.size = 38});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LockPainter(color));
}

class _LockPainter extends CustomPainter {
  const _LockPainter(this.color);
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

    final body = RRect.fromRectAndRadius(const Rect.fromLTWH(5, 10.5, 14, 10.5), const Radius.circular(2.4));
    final shackle = Path()
      ..moveTo(8.2, 10.5)
      ..lineTo(8.2, 7.2)
      ..arcToPoint(const Offset(15.8, 7.2), radius: const Radius.circular(3.8), clockwise: true)
      ..lineTo(15.8, 10.5);

    canvas.drawRRect(body, p);
    canvas.drawPath(shackle, p);

    // Keyhole dot + stem
    canvas.drawCircle(const Offset(12, 15.0), 1.3, p..style = PaintingStyle.fill);
    canvas.drawLine(
      const Offset(12, 16.0),
      const Offset(12, 18.2),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.85
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LockPainter old) => old.color != color;
}

/// Right-side side-stand indicator matching Cockpit's icon-only fault indicator style.
class CockpitSideStandIndicator extends StatelessWidget {
  const CockpitSideStandIndicator({super.key, required this.down, required this.p});
  final bool down;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final color = down ? p.warning : p.ash.withValues(alpha: 0.28);
    return SizedBox(
      key: const ValueKey('cockpit-side-stand'),
      width: 80,
      height: 80,
      child: Center(
        child: CustomPaint(
          size: const Size.square(38),
          painter: _SideStandPainter(color: color, lit: down),
        ),
      ),
    );
  }
}

class _SideStandPainter extends CustomPainter {
  const _SideStandPainter({required this.color, required this.lit});
  final Color color;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lit ? 2.2 : 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(5, 7)
      ..lineTo(15, 7)
      ..moveTo(11, 7)
      ..lineTo(16.5, 19)
      ..moveTo(14.5, 19)
      ..lineTo(19.5, 19);

    canvas.drawPath(path, p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SideStandPainter old) => old.color != color || old.lit != lit;
}

/// Left-side fault indicator matching Cockpit's icon-only glyph design.
class CockpitFaultIndicator extends StatelessWidget {
  const CockpitFaultIndicator({
    super.key,
    required this.active,
    required this.critical,
    required this.p,
  });

  final bool active;
  final bool critical;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final color = active ? (critical ? p.critical : p.warning) : p.ash.withValues(alpha: 0.28);
    return SizedBox(
      key: const ValueKey('cockpit-fault'),
      width: 80,
      height: 80,
      child: Center(
        child: CustomPaint(
          size: const Size.square(38),
          painter: _FaultPainter(color: color, lit: active),
        ),
      ),
    );
  }
}

class _FaultPainter extends CustomPainter {
  const _FaultPainter({required this.color, required this.lit});
  final Color color;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lit ? 2.2 : 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final tri = Path()
      ..moveTo(12, 3.5)
      ..lineTo(21.2, 19.5)
      ..quadraticBezierTo(21.6, 20.3, 20.6, 20.3)
      ..lineTo(3.4, 20.3)
      ..quadraticBezierTo(2.4, 20.3, 2.8, 19.5)
      ..close();
    canvas.drawPath(tri, p);
    canvas.drawLine(const Offset(12, 9.5), const Offset(12, 14.2), p);
    canvas.drawCircle(const Offset(12, 17.2), 1.1, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FaultPainter old) => old.color != color || old.lit != lit;
}
