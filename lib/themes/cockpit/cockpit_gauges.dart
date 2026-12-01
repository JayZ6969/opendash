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
    required this.regenColor,
    this.speedMax = 0,
    this.speedUnit = '',
    this.powerWord = '',
    this.chargingMode = false,
    this.reverseMode = false,
    this.chargingFlow = 0.0,
    this.decorOnly = false,
  });

  /// Only the parts that never move with the speed or the charge
  /// ([_drawDecor]), as a layer of their own over the gauges; the gauges
  /// layer leaves them out.
  const CockpitChevronPainter.decor({
    required this.modeAccent,
    required this.isLight,
    required this.ink,
    required this.bone,
  })  : speedFraction = 0,
        powerFraction = 0,
        isRegen = false,
        regenColor = const Color(0x00000000),
        speedMax = 0,
        speedUnit = '',
        powerWord = '',
        chargingMode = false,
        reverseMode = false,
        chargingFlow = 0,
        decorOnly = true;

  /// 0..1 of [speedMax] (or the entrance's sweep, or the charge).
  final double speedFraction;

  /// The speed dial's full scale in the rider's unit, from the fastest this
  /// scooter has gone (`HeroView.dialMax`): the ticks are labelled from it.
  final int speedMax;
  final String speedUnit;

  /// 0..1 of what this scooter has reported as its peak power or regen
  /// (`PowerView.fraction`), or the sweep, or the charge.
  final double powerFraction;

  /// POWER, REGEN or LIMIT over the right chevron.
  final String powerWord;
  final bool isRegen;
  final Color regenColor;
  final Color modeAccent;
  final bool isLight;
  final Color ink;
  final Color bone;
  final bool chargingMode;
  final bool reverseMode;
  final double chargingFlow;
  final bool decorOnly;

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

    const leftPts = [Offset(405, 650), Offset(240, 384), Offset(405, 120)];
    const leftInner = [Offset(485, 650), Offset(335, 384), Offset(485, 120)];
    const rightPts = [Offset(875, 650), Offset(1040, 384), Offset(875, 120)];
    const rightInner = [Offset(795, 650), Offset(945, 384), Offset(795, 120)];

    if (decorOnly) {
      _drawDecor(canvas, leftPts, leftInner, false);
      _drawDecor(canvas, rightPts, rightInner, true);
      canvas.restore();
      return;
    }

    _drawCenterMesh(canvas);

    _drawLowerGlowBlades(canvas, leftPts, leftInner, rightPts, rightInner);

    final leftTicks = chargingMode
        ? [
            for (int p = 0; p <= 100; p += 10)
              _Tick(t: p / 100.0, major: p % 20 == 0, label: p % 20 == 0 ? '$p' : null),
          ]
        : [
            if (speedMax > 0)
              for (int s = 0; s <= speedMax; s += 10)
                _Tick(t: s / speedMax, major: s % 20 == 0, label: s % 20 == 0 ? '$s' : null),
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
        // A share of the scooter's own peak: no number of one model's.
        : [
            for (int i = 0; i <= 8; i++) _Tick(t: i / 8, major: i.isEven),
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
      _drawText(canvas, speedUnit, const Offset(412, 100), TextAlign.left, bone, 20);
      _drawText(canvas, powerWord, const Offset(868, 100), TextAlign.right, isRegen ? regenColor : bone, 20);
    }

    canvas.restore();
  }

  void _drawCenterMesh(Canvas canvas) {
    final baseColor = modeAccent;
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
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [bot, top, const Color(0x00000000)],
          stops: const [0.0, 0.45, 1.0],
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
          modeAccent.withValues(alpha: 0.16),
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

      // The mode's colour all the way up: red is a fault's, never a speed's.
      final fill = isRegen ? regenColor : activeColor;
      final blockColors = [fill.withValues(alpha: isCharging ? 0.12 : 0.18), fill.withValues(alpha: 0.85)];
      const blockStops = [0.0, 1.0];

      final blockPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: blockColors,
          stops: blockStops,
        ).createShader(Rect.fromPoints(pA, ipB));
      canvas.drawPath(blockPath, blockPaint);

      if (isCharging && chargingFlow > 0.0) {
        final flowCenter = chargingFlow.clamp(0.0, 1.0);
        final edgeFade = (flowCenter < 0.15
                ? flowCenter / 0.15
                : (flowCenter > 0.85 ? (1.0 - flowCenter) / 0.15 : 1.0))
            .clamp(0.0, 1.0);
        final pulseCol = Color.lerp(fill, bone, 0.45) ?? fill;
        final s0 = (flowCenter - 0.22).clamp(0.0, 1.0);
        final s1 = flowCenter.clamp(0.0, 1.0);
        final s2 = (flowCenter + 0.22).clamp(0.0, 1.0);
        final flowPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              pulseCol.withValues(alpha: 0.0),
              pulseCol.withValues(alpha: 0.48 * edgeFade),
              pulseCol.withValues(alpha: 0.0),
            ],
            stops: [s0, s1, s2],
          ).createShader(Rect.fromPoints(pA, ipB));
        canvas.drawPath(blockPath, flowPaint);
      }

      final hOut = _ptOn(pts, f);
      final hIn = _ptOn(innerPts, f);
      if (!isLight) {
        final glowPaint = Paint()
          ..color = fill.withValues(alpha: 0.75)
          ..strokeWidth = 8.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
        canvas.drawLine(hOut, hIn, glowPaint);
      }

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

    final dir = isRight ? -1.0 : 1.0;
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
        ..color = reverseMode ? modeAccent : modeAccent.withValues(alpha: 0.75)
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
      final tickCol = tk.major ? bone : bone.withValues(alpha: 0.5);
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
          bone,
          22,
        );
      }
    }
  }

  /// The mode bars beside the chevrons, the top wings and the bottom
  /// separators with their glow: nothing in them moves with the speed, so
  /// they are their own layer ([decorOnly]) and their blurs are not redrawn
  /// on every speed frame.
  void _drawDecor(Canvas canvas, List<Offset> pts, List<Offset> innerPts, bool isRight) {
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
    final extraBarShader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        modeAccent.withValues(alpha: isLight ? 0.10 : 0.14),
        modeAccent.withValues(alpha: isLight ? 0.45 : 0.62),
        modeAccent.withValues(alpha: isLight ? 0.85 : 0.96),
      ],
      stops: const [0.0, 0.42, 1.0],
    ).createShader(Rect.fromPoints(barOutA, barInC));
    canvas.drawPath(
      extraBar,
      Paint()
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            modeAccent.withValues(alpha: 0.04),
            modeAccent.withValues(alpha: 0.48),
            modeAccent.withValues(alpha: 0.72),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromPoints(barOutA, barInC)),
    );
    canvas.drawPath(
      extraBar,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = extraBarShader,
    );

    // Top horizontal wing: crisp white outer half + 3 equal M-color dashes on both gauges
    canvas.drawLine(
      pts[2],
      Offset(pts[2].dx + dir * 50, pts[2].dy),
      Paint()
        ..color = bone
        ..strokeWidth = 2.4,
    );

    // One dash in the mode's colour beyond the white half of the wing.
    final dashStart = pts[2].dx + dir * 55;
    canvas.drawRect(
      Rect.fromLTWH(isRight ? dashStart - 45 : dashStart, pts[2].dy - 1.5, 45, 3.0),
      Paint()..color = modeAccent,
    );

    // Bottom outward separator line + mode-coloured glow fading to transparent at both ends
    final sepStart = Offset(pts[0].dx + (isRight ? 54.0 : -54.0), pts[0].dy);
    final sepEnd = Offset(isRight ? 1220.0 : 60.0, pts[0].dy);
    final sepLeft = sepStart.dx < sepEnd.dx ? sepStart.dx : sepEnd.dx;
    final sepRight = sepStart.dx > sepEnd.dx ? sepStart.dx : sepEnd.dx;
    final sepRect = Rect.fromLTRB(sepLeft, pts[0].dy - 12.0, sepRight, pts[0].dy + 12.0);
    final sepBegin = isRight ? Alignment.centerLeft : Alignment.centerRight;
    final sepEndAlign = isRight ? Alignment.centerRight : Alignment.centerLeft;

    if (!isLight) {
      canvas.drawLine(
        sepStart,
        sepEnd,
        Paint()
          ..strokeWidth = 10.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
          ..shader = LinearGradient(
            begin: sepBegin,
            end: sepEndAlign,
            colors: [
              modeAccent.withValues(alpha: 0.0),
              modeAccent.withValues(alpha: 0.72),
              modeAccent.withValues(alpha: 0.30),
              modeAccent.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.18, 0.60, 1.0],
          ).createShader(sepRect),
      );
      canvas.drawLine(
        sepStart,
        sepEnd,
        Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..shader = LinearGradient(
            begin: sepBegin,
            end: sepEndAlign,
            colors: [
              modeAccent.withValues(alpha: 0.0),
              modeAccent.withValues(alpha: 0.88),
              modeAccent.withValues(alpha: 0.40),
              modeAccent.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.16, 0.58, 1.0],
          ).createShader(sepRect),
      );
    }
    canvas.drawLine(
      sepStart,
      sepEnd,
      Paint()
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: sepBegin,
          end: sepEndAlign,
          colors: [
            bone.withValues(alpha: 0.0),
            bone.withValues(alpha: 0.72),
            bone.withValues(alpha: 0.25),
            bone.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.14, 0.58, 1.0],
        ).createShader(sepRect),
    );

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
      oldDelegate.speedMax != speedMax ||
      oldDelegate.speedUnit != speedUnit ||
      oldDelegate.powerWord != powerWord ||
      oldDelegate.isRegen != isRegen ||
      oldDelegate.regenColor != regenColor ||
      oldDelegate.bone != bone ||
      oldDelegate.modeAccent != modeAccent ||
      oldDelegate.isLight != isLight ||
      oldDelegate.chargingMode != chargingMode ||
      oldDelegate.reverseMode != reverseMode ||
      oldDelegate.chargingFlow != chargingFlow ||
      oldDelegate.decorOnly != decorOnly;
}

class _Tick {
  const _Tick({required this.t, required this.major, this.label});
  final double t;
  final bool major;
  final String? label;
}
