import 'package:flutter/widgets.dart';

/// Paints the Twin-chevron twin-chevron gauges, subtle center
/// polygonal mesh, and lower diagonal glow blades on a 1280×768 canvas.
class CockpitChevronPainter extends CustomPainter {
  const CockpitChevronPainter({
    required this.speedFraction,
    required this.powerFraction,
    required this.isRegen,
    required this.modeAccent,
    required this.isLight,
    required this.ink,
    required this.bone,
    required this.critical,
    this.chargingMode = false,
    this.reverseMode = false,
  });

  /// 0..1 of 120 km/h (or sweep / SOC value).
  final double speedFraction;

  /// 0..1 of peak power/current (or sweep / SOC value).
  final double powerFraction;
  final bool isRegen;
  final Color modeAccent;
  final bool isLight;
  final Color ink;
  final Color bone;
  final Color critical;
  final bool chargingMode;
  final bool reverseMode;

  static Offset _ptOn(List<Offset> pts, double t) {
    final c = t.clamp(0.0, 1.0);
    if (c <= 0.5) {
      final u = c * 2;
      return Offset(
        pts[0].dx + (pts[1].dx - pts[0].dx) * u,
        pts[0].dy + (pts[1].dy - pts[0].dy) * u,
      );
    }
    final u = (c - 0.5) * 2;
    return Offset(
      pts[1].dx + (pts[2].dx - pts[1].dx) * u,
      pts[1].dy + (pts[2].dy - pts[1].dy) * u,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 1280.0;
    final sy = size.height / 768.0;
    canvas.save();
    canvas.scale(sx, sy);

    _drawCenterMesh(canvas);

    const leftPts = [Offset(405, 650), Offset(240, 384), Offset(405, 120)];
    const leftInner = [Offset(485, 650), Offset(335, 384), Offset(485, 120)];
    const rightPts = [Offset(875, 650), Offset(1040, 384), Offset(875, 120)];
    const rightInner = [Offset(795, 650), Offset(945, 384), Offset(795, 120)];

    _drawLowerGlowBlades(canvas, leftPts, leftInner, rightPts, rightInner);

    final leftTicks = chargingMode
        ? [
            for (int p = 0; p <= 100; p += 10)
              _Tick(t: p / 100.0, major: p % 20 == 0, label: p % 20 == 0 ? '$p' : null),
          ]
        : [
            for (int s = 0; s <= 120; s += 10)
              _Tick(
                t: s / 120.0,
                major: s % 20 == 0,
                label: s % 20 == 0 ? '$s' : null,
                red: s >= 110,
              ),
          ];

    _drawChevron(
      canvas: canvas,
      pts: leftPts,
      innerPts: leftInner,
      ticks: leftTicks,
      fraction: speedFraction,
      isRight: false,
      isRegen: false,
      isCharging: chargingMode,
      activeColor: modeAccent,
    );

    final rightTicks = chargingMode
        ? [
            for (int p = 0; p <= 100; p += 10)
              _Tick(t: p / 100.0, major: p % 20 == 0, label: p % 20 == 0 ? '$p' : null),
          ]
        : const [
            _Tick(t: 0.0, major: true, label: '0'),
            _Tick(t: 0.167, major: false),
            _Tick(t: 0.333, major: true, label: '40'),
            _Tick(t: 0.50, major: false),
            _Tick(t: 0.667, major: true, label: '80'),
            _Tick(t: 0.833, major: false),
            _Tick(t: 0.917, major: false, red: true),
            _Tick(t: 1.0, major: true, label: '120', red: true),
          ];

    _drawChevron(
      canvas: canvas,
      pts: rightPts,
      innerPts: rightInner,
      ticks: rightTicks,
      fraction: powerFraction,
      isRight: true,
      isRegen: !chargingMode && isRegen,
      isCharging: chargingMode,
      activeColor: modeAccent,
    );

    if (!chargingMode) {
      // Top wing unit headers
      _drawText(canvas, 'km/h', const Offset(412, 106), TextAlign.left, bone.withValues(alpha: 0.8), 18);
      _drawText(
        canvas,
        isRegen ? 'REGEN (A)' : 'AMPS (A)',
        const Offset(868, 106),
        TextAlign.right,
        bone.withValues(alpha: 0.8),
        18,
      );
    }

    canvas.restore();
  }

  void _drawCenterMesh(Canvas canvas) {
    final baseColor = isLight ? const Color(0xFF3B82F6) : const Color(0xFF38BDF8);
    final baseAlpha = isLight ? 0.10 : 0.19;
    const meshRect = Rect.fromLTWH(435, 118, 410, 454);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.52,
        colors: [
          baseColor.withValues(alpha: baseAlpha),
          baseColor.withValues(alpha: baseAlpha * 0.55),
          baseColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(meshRect);

    const startX = 460.0;
    const startY = 126.0;
    const dx = 52.0;
    const dy = 48.0;
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 8; c++) {
        final x = startX + c * dx + (r.isOdd ? dx / 2 : 0);
        final y = startY + r * dy;
        final path = Path()
          ..moveTo(x, y)
          ..lineTo(x + dx / 2, y + dy)
          ..lineTo(x - dx / 2, y + dy)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  void _drawLowerGlowBlades(
    Canvas canvas,
    List<Offset> leftPts,
    List<Offset> leftInner,
    List<Offset> rightPts,
    List<Offset> rightInner,
  ) {
    void blade(Offset pOut0, Offset pOut1, Offset pIn1, Offset pIn0, Color top, Color bot) {
      final path = Path()
        ..moveTo(pOut0.dx, pOut0.dy)
        ..lineTo(pOut1.dx, pOut1.dy)
        ..lineTo(pIn1.dx, pIn1.dy)
        ..lineTo(pIn0.dx, pIn0.dy)
        ..close();
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [bot, top, const Color(0x00000000)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromPoints(pOut0, pIn1));
      canvas.drawPath(path, paint);
    }

    blade(
      _ptOn(leftPts, 0.0),
      _ptOn(leftPts, 0.36),
      _ptOn(leftInner, 0.36),
      _ptOn(leftInner, 0.0),
      modeAccent.withValues(alpha: 0.38),
      modeAccent.withValues(alpha: 0.20),
    );
    blade(
      _ptOn(rightPts, 0.0),
      _ptOn(rightPts, 0.38),
      _ptOn(rightInner, 0.38),
      _ptOn(rightInner, 0.0),
      modeAccent.withValues(alpha: 0.42),
      modeAccent.withValues(alpha: 0.22),
    );
  }

  void _drawChevron({
    required Canvas canvas,
    required List<Offset> pts,
    required List<Offset> innerPts,
    required List<_Tick> ticks,
    required double fraction,
    required bool isRight,
    required bool isRegen,
    required bool isCharging,
    required Color activeColor,
  }) {
    // Inner track subtle icy-blue/white bevel gradient (Twin-chevron glass look)
    final bevelPath = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..lineTo(pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy)
      ..lineTo(innerPts[2].dx, innerPts[2].dy)
      ..lineTo(innerPts[1].dx, innerPts[1].dy)
      ..lineTo(innerPts[0].dx, innerPts[0].dy)
      ..close();
    final bevelPaint = Paint()
      ..shader = LinearGradient(
        begin: isRight ? Alignment.centerRight : Alignment.centerLeft,
        end: isRight ? Alignment.centerLeft : Alignment.centerRight,
        colors: [
          const Color(0x2860A5FA),
          bone.withValues(alpha: 0.08),
          bone.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromPoints(pts[1], innerPts[1]));
    canvas.drawPath(bevelPath, bevelPaint);

    // Active illuminated block + leading bar starting from 0 (clipped to chevron track)
    final f = fraction.clamp(0.0, 1.0);
    if (f > 0.005) {
      canvas.save();
      canvas.clipPath(bevelPath);

      const bandStart = 0.0;
      final pA = _ptOn(pts, bandStart);
      final pB = _ptOn(pts, f);
      final ipA = _ptOn(innerPts, bandStart);
      final ipB = _ptOn(innerPts, f);

      final blockPath = Path()..moveTo(pA.dx, pA.dy);
      if (f > 0.5) {
        blockPath.lineTo(pts[1].dx, pts[1].dy);
      }
      blockPath.lineTo(pB.dx, pB.dy);
      blockPath.lineTo(ipB.dx, ipB.dy);
      if (f > 0.5) {
        blockPath.lineTo(innerPts[1].dx, innerPts[1].dy);
      }
      blockPath.lineTo(ipA.dx, ipA.dy);
      blockPath.close();

      const redThreshold = 0.50; // Both gauges transition to red at the exact same middle apex (60 km/h / 75 A)
      final List<Color> blockColors;
      final List<double> blockStops;
      if (isCharging) {
        blockColors = [activeColor.withValues(alpha: 0.12), activeColor.withValues(alpha: 0.85)];
        blockStops = const [0.0, 1.0];
      } else if (isRegen) {
        blockColors = const [Color(0x0D38BDF8), Color(0xD938BDF8)];
        blockStops = const [0.0, 1.0];
      } else if (f > redThreshold) {
        final split = (redThreshold / f).clamp(0.05, 0.95);
        blockColors = [
          activeColor.withValues(alpha: 0.18),
          activeColor.withValues(alpha: 0.82),
          critical.withValues(alpha: 0.92),
        ];
        blockStops = [0.0, split, 1.0];
      } else {
        blockColors = [activeColor.withValues(alpha: 0.18), activeColor.withValues(alpha: 0.85)];
        blockStops = const [0.0, 1.0];
      }

      final blockPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: blockColors,
          stops: blockStops,
        ).createShader(Rect.fromPoints(pA, ipB));
      canvas.drawPath(blockPath, blockPaint);

      final hOut = _ptOn(pts, f);
      final hIn = _ptOn(innerPts, f);
      final isOverRedThreshold = !isCharging && !isRegen && f > redThreshold;
      final glowColor = isRegen ? const Color(0xFF38BDF8) : (isOverRedThreshold ? critical : activeColor);
      final glowPaint = Paint()
        ..color = glowColor.withValues(alpha: 0.75)
        ..strokeWidth = 8.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawLine(hOut, hIn, glowPaint);

      final barPaint = Paint()
        ..color = bone
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(hOut, hIn, barPaint);
      canvas.restore();
    }

    // Outer white rail
    final outerPath = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..lineTo(pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy);
    canvas.drawPath(
      outerPath,
      Paint()
        ..color = bone
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // Inner rail
    final innerPath = Path()
      ..moveTo(innerPts[0].dx, innerPts[0].dy)
      ..lineTo(innerPts[1].dx, innerPts[1].dy)
      ..lineTo(innerPts[2].dx, innerPts[2].dy);
    canvas.drawPath(
      innerPath,
      Paint()
        ..color = bone.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Extra constant thick angled bar beside each gauge, colored by active mode
    final dir = isRight ? -1.0 : 1.0;
    final barOutA = _ptOn(innerPts, 0.06) + Offset(dir * 14, 0);
    final barOutB = _ptOn(innerPts, 0.50) + Offset(dir * 14, 0);
    final barOutC = _ptOn(innerPts, 0.94) + Offset(dir * 14, 0);
    final barInA = _ptOn(innerPts, 0.06) + Offset(dir * 40, 0);
    final barInB = _ptOn(innerPts, 0.50) + Offset(dir * 40, 0);
    final barInC = _ptOn(innerPts, 0.94) + Offset(dir * 40, 0);
    final extraBar = Path()
      ..moveTo(barOutA.dx, barOutA.dy)
      ..lineTo(barOutB.dx, barOutB.dy)
      ..lineTo(barOutC.dx, barOutC.dy)
      ..lineTo(barInC.dx, barInC.dy)
      ..lineTo(barInB.dx, barInB.dy)
      ..lineTo(barInA.dx, barInA.dy)
      ..close();
    canvas.drawPath(
      extraBar,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            modeAccent.withValues(alpha: 0.06),
            modeAccent.withValues(alpha: 0.44),
            modeAccent.withValues(alpha: 0.22),
            modeAccent.withValues(alpha: 0.03),
          ],
          stops: const [0.0, 0.28, 0.55, 1.0],
        ).createShader(Rect.fromPoints(barOutA, barInC)),
    );

    // Top horizontal wing: crisp white outer half + 3 equal M-color dashes on both gauges
    canvas.drawLine(
      pts[2],
      Offset(pts[2].dx + dir * 50, pts[2].dy),
      Paint()
        ..color = bone
        ..strokeWidth = 2.4,
    );

    const mCols = [Color(0xFFEF4444), Color(0xFF2563EB), Color(0xFF38BDF8)];
    for (int i = 0; i < mCols.length; i++) {
      // On left gauge: cyan -> blue -> red moving inward; on right gauge: cyan -> blue -> red from inner tip
      final idx = isRight ? (2 - i) : i;
      final startX = pts[2].dx + dir * (55 + i * 16);
      final leftX = isRight ? startX - 13 : startX;
      canvas.drawRect(
        Rect.fromLTWH(leftX, pts[2].dy - 1.5, 13, 3.0),
        Paint()..color = mCols[idx],
      );
    }

    // Bottom outward separator line (starts clear of the '0' label)
    final sepStart = Offset(pts[0].dx + (isRight ? 54.0 : -54.0), pts[0].dy);
    final sepEnd = Offset(isRight ? 1220.0 : 60.0, pts[0].dy);
    canvas.drawLine(
      sepStart,
      sepEnd,
      Paint()
        ..strokeWidth = 1.8
        ..shader = LinearGradient(
          begin: isRight ? Alignment.centerLeft : Alignment.centerRight,
          end: isRight ? Alignment.centerRight : Alignment.centerLeft,
          colors: [bone.withValues(alpha: 0.72), bone.withValues(alpha: 0.25), bone.withValues(alpha: 0.0)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromPoints(sepStart, sepEnd)),
    );

    // Bottom inward horizontal wing + amber/mode accent line
    canvas.drawLine(
      pts[0],
      Offset(pts[0].dx + dir * 74, pts[0].dy),
      Paint()
        ..color = bone.withValues(alpha: 0.45)
        ..strokeWidth = 1.5,
    );
    canvas.drawLine(
      Offset(pts[0].dx + dir * 32, pts[0].dy + 8),
      Offset(pts[0].dx + dir * 105, pts[0].dy + 8),
      Paint()
        ..color = reverseMode ? modeAccent : const Color(0xBFF97316)
        ..strokeWidth = reverseMode ? 3.0 : 2.0,
    );

    if (reverseMode) {
      final revBar = Paint()
        ..color = modeAccent.withValues(alpha: 0.72)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      for (final t in const [0.10, 0.20, 0.30]) {
        final a = _ptOn(innerPts, t);
        final b = _ptOn(innerPts, t + 0.05);
        canvas.drawLine(Offset(a.dx + dir * 8, a.dy), Offset(b.dx + dir * 8, b.dy), revBar);
      }
    }

    // Ticks and larger bold gauge numbers
    for (final tk in ticks) {
      final pOut = _ptOn(pts, tk.t);
      final pIn = _ptOn(innerPts, tk.t);
      final len = tk.major ? 0.36 : 0.18;
      final pTick = Offset(pOut.dx + (pIn.dx - pOut.dx) * len, pOut.dy + (pIn.dy - pOut.dy) * len);
      final tickCol = (tk.red && tk.t < 0.99) ? critical : (tk.major ? bone : bone.withValues(alpha: 0.5));
      canvas.drawLine(
        pOut,
        pTick,
        Paint()
          ..color = tickCol
          ..strokeWidth = tk.major ? 2.4 : 1.3,
      );

      if (tk.label != null) {
        _drawText(
          canvas,
          tk.label!,
          Offset(pOut.dx + (isRight ? 18 : -18), pOut.dy),
          isRight ? TextAlign.left : TextAlign.right,
          tk.red ? critical : bone,
          22,
        );
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset anchor, TextAlign align, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Chakra Petch',
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.right ? anchor.dx - tp.width : anchor.dx;
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CockpitChevronPainter oldDelegate) =>
      oldDelegate.speedFraction != speedFraction ||
      oldDelegate.powerFraction != powerFraction ||
      oldDelegate.isRegen != isRegen ||
      oldDelegate.modeAccent != modeAccent ||
      oldDelegate.isLight != isLight ||
      oldDelegate.chargingMode != chargingMode ||
      oldDelegate.reverseMode != reverseMode;
}

class _Tick {
  const _Tick({required this.t, required this.major, this.label, this.red = false});
  final double t;
  final bool major;
  final String? label;
  final bool red;
}
