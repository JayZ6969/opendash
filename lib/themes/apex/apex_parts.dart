// Drawing pieces of the Apex look, from hrishiuttekar's Flutter port of
// Apex (feat/apex-layout): painted LED segments that ease between colours,
// the slanted parallelogram, the shared swap transition.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

abstract final class ApexType {
  static const family = 'Barlow Condensed';

  static TextStyle style(double size, Color color, {double spacing = 0, bool bold = true}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        height: 1.0,
        letterSpacing: spacing,
        color: color,
        fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

abstract final class ApexShape {
  static const segmentRadius = 4.0;
  static const slantRadius = 6.0;

  /// How far a slanted shape leans, as a share of its height.
  static const slant = 0.29;
}

/// A row of LED-style segments, each with its own colour. Painted, not built
/// from boxes: the power band changes at 30 Hz on a ride. Each segment eases
/// to its new colour; a new value mid-ease carries on from where it is.
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.colors, required this.segment, required this.gap, required this.height});
  final List<Color> colors;
  final double segment;
  final double gap;
  final double height;

  static const ease = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final n = colors.length;
    return TweenAnimationBuilder<List<Color>>(
      tween: _ColorsTween(end: colors),
      duration: ease,
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) =>
          CustomPaint(size: Size(n * segment + (n - 1) * gap, height), painter: _SegmentPainter(shown, segment, gap)),
    );
  }
}

class _ColorsTween extends Tween<List<Color>> {
  _ColorsTween({super.end});

  @override
  List<Color> lerp(double t) {
    final a = begin, b = end!;
    if (a == null || a.length != b.length) return b;
    return [for (var i = 0; i < b.length; i++) Color.lerp(a[i], b[i], t)!];
  }
}

class _SegmentPainter extends CustomPainter {
  _SegmentPainter(this.colors, this.segment, this.gap);
  final List<Color> colors;
  final double segment;
  final double gap;

  // One paint for every frame: no allocation per segment in the hot path.
  final _paint = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final lean = (size.height * ApexShape.slant).clamp(0.0, segment * 0.45);
    for (var i = 0; i < colors.length; i++) {
      _paint.color = colors[i];
      final x = i * (segment + gap);
      canvas.drawPath(
        smoothPolygon([Offset(x + lean, 0), Offset(x + segment, 0), Offset(x + segment - lean, size.height), Offset(x, size.height)],
            ApexShape.segmentRadius),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentPainter old) => !listEquals(old.colors, colors) || old.segment != segment || old.gap != gap;
}

/// A closed polygon through [points], each corner rounded by [radius].
Path smoothPolygon(List<Offset> points, double radius) {
  final path = Path();
  final n = points.length;
  for (var i = 0; i < n; i++) {
    final prev = points[(i - 1 + n) % n], at = points[i], next = points[(i + 1) % n];
    final toPrev = prev - at, toNext = next - at;
    final r = [radius, toPrev.distance / 2, toNext.distance / 2].reduce((a, b) => a < b ? a : b);
    final from = at + toPrev / toPrev.distance * r;
    final to = at + toNext / toNext.distance * r;
    if (i == 0) {
      path.moveTo(from.dx, from.dy);
    } else {
      path.lineTo(from.dx, from.dy);
    }
    path.quadraticBezierTo(at.dx, at.dy, to.dx, to.dy);
  }
  return path..close();
}

/// A parallelogram leaning right: the mode badge and the slash.
class Slant extends StatelessWidget {
  const Slant({super.key, required this.color, this.child, this.outline});
  final Color color;
  final Color? outline;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SlantPainter(color, outline), child: child);
}

class _SlantPainter extends CustomPainter {
  _SlantPainter(this.color, this.outline);
  final Color color;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    final l = (size.height * ApexShape.slant).clamp(0.0, size.width * 0.45);
    final p = smoothPolygon([Offset(l, 0), Offset(size.width, 0), Offset(size.width - l, size.height), Offset(0, size.height)], ApexShape.slantRadius);
    canvas.drawPath(p, Paint()..color = color);
    if (outline != null) {
      canvas.drawPath(
          p,
          Paint()
            ..color = outline!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_SlantPainter old) => old.color != color || old.outline != outline;
}

/// The flat graphite cell every Apex readout sits in.
class ApexCell extends StatelessWidget {
  const ApexCell({super.key, required this.palette, required this.child, this.accent, this.width, this.height, this.padding});
  final DashPalette palette;
  final Widget child;
  final Color? accent;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: palette.inkLift,
          borderRadius: BorderRadius.circular(4),
          border: Border(left: BorderSide(color: accent ?? palette.slate, width: 4)),
        ),
        child: child,
      );
}

/// A label over a value.
class ApexReadout extends StatelessWidget {
  const ApexReadout(
      {super.key, required this.label, required this.value, required this.palette, this.color, this.unit, this.size = 40, this.valueKey, this.labelColor});
  final String label;
  final String value;
  final String? unit;
  final DashPalette palette;
  final Color? color;
  final Color? labelColor;

  /// The value's size; never under 28 on the dash.
  final double size;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, style: ApexType.style(20, labelColor ?? palette.ash, spacing: 2)),
          const SizedBox(height: 6),
          // A long odometer in miles shrinks a little rather than spill.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value, key: valueKey, style: ApexType.style(size, color ?? palette.bone)),
                if (unit != null) ...[const SizedBox(width: 4), Text(unit!, style: ApexType.style(20, palette.ash))],
              ],
            ),
          ),
        ],
      );
}

/// Cross-fades a child that changes, with a little rise and scale.
Widget apexSwitch({required Widget child, double rise = 0.12, double scale = 0.96, AlignmentGeometry alignment = Alignment.center}) =>
    AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: Offset(0, rise), end: Offset.zero).animate(anim),
          child: ScaleTransition(scale: Tween(begin: scale, end: 1.0).animate(anim), child: child),
        ),
      ),
      child: child,
    );

/// A page dot: a short slant, long and orange on the page shown.
class ApexDot extends StatelessWidget {
  const ApexDot({super.key, required this.active, required this.on, required this.off});
  final bool active;
  final Color on;
  final Color off;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        width: active ? 40 : 18,
        height: 10,
        child: Slant(color: active ? on : off),
      );
}

/// A page's caps title.
class ApexPageTitle extends StatelessWidget {
  const ApexPageTitle(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(text, style: ApexType.style(20, color, spacing: 3));
}
