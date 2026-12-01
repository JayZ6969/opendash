// The moving art behind a Motion theme's readouts: one ticker, one painter,
// fed from the kit's readouts. The art only draws; it reads nothing but
// what the kit hands the cluster, and it takes no taps.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

double clampD(double v, double a, double b) => v < a ? a : (v > b ? b : v);
double lerpD(double a, double b, double t) => a + (b - a) * t;
double easeOut(double x) => 1 - math.pow(1 - clampD(x, 0, 1), 3).toDouble();
double easeIO(double x) {
  x = clampD(x, 0, 1);
  return x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
}

Color withA(Color c, double a) => c.withValues(alpha: clampD(a, 0, 1) * c.a);

/// What the art draws from, read once per change of the readouts.
class ArtInput {
  const ArtInput({required this.palette, required this.accent, required this.speed, required this.power, required this.regen, required this.kind});

  final DashPalette palette;

  /// The accent the dash wears now: the mode's, or reverse, parked,
  /// charging.
  final Color accent;

  /// 0..1 of 120 km/h: the hero's number, 0 when it shows a letter.
  final double speed;

  /// 0..1 of what this scooter has reported, out or regen.
  final double power;
  final bool regen;
  final HeroKind kind;

  bool get light => palette.isLight;
  bool get reverse => kind == HeroKind.reverse;
}

/// One theme's drawing and the state it keeps between frames (phases,
/// particles, smoothed values). Paints on the 1280x768 design canvas.
abstract class MotionArt {
  /// Speed and power eased toward the readouts, so the art glides where
  /// the digits jump.
  double speed = 0, power = 0;

  /// Seconds since the dash came up, and since the accent last changed
  /// (large when it never has): the start-up sweep and the mode burst.
  double boot = 0, change = 99;

  /// The clock at the last frame painted.
  double last = -1;

  /// The accent eased over a mode change, and the one before it.
  Color accent = const Color(0xFFFFFFFF);
  Color previous = const Color(0xFFFFFFFF);

  void advance(ArtInput a, double dt) {
    final k = math.min(1.0, dt * 5);
    speed = lerpD(speed, a.speed, k);
    power = lerpD(power, a.power, k);
    boot += dt;
    change += dt;
  }

  /// The mode change eased over 0.9 s: 0 the old accent, 1 the new.
  double get modeK => easeIO(change / .9);

  /// The accent drawn now, between [previous] and the current one.
  Color get tint => Color.lerp(previous, accent, modeK)!;

  /// A burst that rises and falls over the second after a mode change.
  double get burst => change < 1.2 ? math.sin(math.pi * change / 1.2) : 0;

  /// The start-up, 0 to 1 over [seconds].
  double booting(double seconds) => clampD(boot / seconds, 0, 1);

  /// Soft light drawn everywhere, the mode badge's field included.
  void paintUnder(Canvas c, ArtInput a) {}

  /// The art itself, kept off the mode badge ([clearField]).
  void paint(Canvas c, ArtInput a, double dt);
}

/// Hosts a [MotionArt]: ticks it while the dash is shown and repaints it
/// alone, under its own boundary.
class ArtLayer extends StatefulWidget {
  const ArtLayer({super.key, required this.input, required this.create});
  final ArtInput input;
  final MotionArt Function() create;

  @override
  State<ArtLayer> createState() => _ArtLayerState();
}

class _ArtLayerState extends State<ArtLayer> with SingleTickerProviderStateMixin {
  late final MotionArt _art = widget.create()
    ..accent = widget.input.accent
    ..previous = widget.input.accent;
  late final Ticker _ticker;
  final _clock = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6)..start();
  }

  @override
  void didUpdateWidget(ArtLayer old) {
    super.didUpdateWidget(old);
    final now = widget.input.accent;
    if (now != _art.accent) {
      _art
        ..previous = _art.tint
        ..accent = now
        ..change = 0;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(key: const ValueKey('motion-art'), size: Size.infinite, painter: _ArtPainter(_art, widget.input, _clock)),
    ),
  );
}

/// Where no art is drawn: the mode badge.
const clearField = Rect.fromLTWH(530, 190, 220, 92);

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.input, this.clock) : super(repaint: clock);
  final MotionArt art;
  final ArtInput input;
  final ValueNotifier<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.value;
    final dt = art.last < 0 ? 0.0 : clampD(now - art.last, 0, .05);
    art.last = now;
    art.advance(input, dt);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 1280, size.height / 768);
    art.paintUnder(canvas, input);
    // The mode's word keeps a clear field: art under a 28 px word drowns it.
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & const Size(1280, 768)),
        Path()..addRRect(RRect.fromRectAndRadius(clearField, const Radius.circular(24))),
      ),
    );
    art.paint(canvas, input, dt);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.input != input || old.art != art;
}

// Drawing helpers shared by the arts.

void strokeArc(Canvas c, Offset center, double r, double a0, double sweep, double width, Color color, {double glow = 0, bool round = true}) {
  final rect = Rect.fromCircle(center: center, radius: r);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = round ? StrokeCap.round : StrokeCap.butt;
  if (glow > 0) {
    c.drawArc(
      rect,
      a0,
      sweep,
      false,
      paint
        ..strokeWidth = width * 2.4
        ..color = withA(color, .45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow / 2),
    );
    paint.maskFilter = null;
  }
  c.drawArc(
    rect,
    a0,
    sweep,
    false,
    paint
      ..strokeWidth = width
      ..color = color,
  );
}

/// A soft round glow of [color], [radius] across, drawn only inside its
/// circle: the ground stays showing everywhere else.
void glowSpot(Canvas c, Offset center, double radius, Color color, double alpha) {
  if (alpha <= 0) return;
  c.drawCircle(center, radius, Paint()..shader = ui.Gradient.radial(center, radius, [withA(color, alpha), withA(color, 0)]));
}

Path polyPath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (final o in pts.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

ui.Gradient linearV(double y0, double y1, List<Color> colors, [List<double>? stops]) =>
    ui.Gradient.linear(Offset(0, y0), Offset(0, y1), colors, stops);
