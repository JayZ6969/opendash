import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'cockpit_gauges.dart';
import 'cockpit_parts.dart';
import 'cockpit_theme.dart' show CockpitLayout, cockpitGlow, cockpitKeyStyle;

/// The charging face: both chevrons fill with the charge, a bolt where the
/// speed stands, and when it will be full (a tap there opens core's limit).
class CockpitChargingFace extends StatefulWidget {
  const CockpitChargingFace(this.kit, {super.key});
  final ClusterKit kit;

  @override
  State<CockpitChargingFace> createState() => _CockpitChargingFaceState();
}

class _CockpitChargingFaceState extends State<CockpitChargingFace> with SingleTickerProviderStateMixin {
  late final AnimationController _flowCtrl;

  @override
  void initState() {
    super.initState();
    _flowCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  }

  /// The flow runs only while a charge is going in: a repeat from the first
  /// frame redrew both chevrons 60 times a second through a charge that
  /// had finished, all night.
  void _flow(bool active) {
    if (active == _flowCtrl.isAnimating) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || active == _flowCtrl.isAnimating) return;
      if (active) {
        _flowCtrl.repeat();
      } else {
        _flowCtrl
          ..stop()
          ..value = 0;
      }
    });
  }

  @override
  void dispose() {
    _flowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kit = widget.kit;
    final p = kit.palette;
    return Stack(
      key: const ValueKey('cockpit-charging'),
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: kit.charging((context, c) {
              final frac = ((c.soc ?? 0) / 100.0).clamp(0.0, 1.0);
              final active = c.charging;
              _flow(active);
              return AnimatedBuilder(
                animation: _flowCtrl,
                builder: (context, _) => CustomPaint(
                  painter: CockpitChevronPainter(
                    speedFraction: frac,
                    powerFraction: frac,
                    isRegen: false,
                    chargingMode: true,
                    chargingFlow: active ? _flowCtrl.value : 0.0,
                    modeAccent: p.charging,
                    regenColor: p.charging,
                    isLight: p.isLight,
                    ink: p.ink,
                    bone: p.bone,
                  ),
                ),
              );
            }),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: CockpitChevronPainter.decor(modeAccent: p.charging, isLight: p.isLight, ink: p.ink, bone: p.bone),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: CockpitLayout.emblemTop,
          child: Center(child: CockpitEmblem(color: p.charging)),
        ),
        Positioned(
          left: CockpitLayout.centerLeft,
          width: CockpitLayout.centerWidth,
          top: CockpitLayout.speedCenteredTop - 42,
          child: kit.charging((context, c) {
            final color = c.complete ? p.eco : (c.notCharging ? p.warning : p.charging);
            final active = c.charging;
            return Center(
              child: AnimatedBuilder(
                animation: _flowCtrl,
                builder: (context, _) {
                  final pulse = active ? 0.5 - 0.5 * math.cos(2 * math.pi * _flowCtrl.value) : 1.0;
                  // Brighter at the pulse's top, never fainter than the
                  // colour itself: faded to 62 % it fell under the contrast
                  // floor on the light palette.
                  final innerColor = active ? (Color.lerp(color, Color.lerp(color, p.bone, 0.32), pulse) ?? color) : color;
                  final glowAlpha = active ? 0.28 + 0.45 * pulse : 0.35;
                  final glowBlur = active ? 10.0 + 18.0 * pulse : 12.0;
                  return Icon(
                    Icons.bolt_rounded,
                    key: const ValueKey('cockpit-charge-bolt'),
                    size: 184,
                    color: innerColor,
                    shadows: p.isLight
                        ? null
                        : [
                            Shadow(
                              color: color.withValues(alpha: glowAlpha),
                              blurRadius: glowBlur,
                            ),
                          ],
                  );
                },
              ),
            );
          }),
        ),
        Positioned(
          left: CockpitLayout.navLeft,
          width: CockpitLayout.navWidth,
          top: CockpitLayout.wordCenteredTop + 16,
          child: kit.charging((context, c) {
            final line = c.complete ? 'CHARGED' : (c.fullAt != null ? 'FULL AT ${c.fullAt}' : c.status.toUpperCase());
            return Center(
              child: kit.chargeLimitKey(
                Center(
                  widthFactor: 1,
                  child: Text(
                    line,
                    key: const ValueKey('cockpit-charge-time'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: CockpitType.style(28, p.bone, spacing: 0.8),
                  ),
                ),
              ),
            );
          }),
        ),
        // The charger cable lives in the trunk: the trunk key where the dash
        // keeps it, under the Apps key's place.
        Positioned(
          left: CockpitLayout.side,
          top: CockpitLayout.trunkTop,
          width: CockpitLayout.keyWidth,
          child: CockpitPressGlow(
            glowColor: cockpitGlow(p),
            builder: (context, pressed) => kit.trunkKey(
              size: const Size(CockpitLayout.keyWidth, CockpitLayout.touch),
              style: cockpitKeyStyle(p, pressed, glyph: (c) => CockpitTrunkGlyph(color: c, size: 36)),
            ),
          ),
        ),
        Positioned(
          left: CockpitLayout.side,
          top: CockpitLayout.rowTop,
          height: CockpitLayout.rowHeight,
          child: kit.battery((context, b) {
            final color = b.seen ? p.ash : levelColor(b.level, p, p.charging);
            return Row(
              children: [
                CockpitSegmentedBar(soc: b.soc, color: color, p: p),
                const SizedBox(width: 16),
                kit.charging((context, c) => Text(c.shownSoc == null ? '—%' : '${c.shownSoc}${c.tenth ?? ''}%',
                    key: const ValueKey('cockpit-charge-soc'), style: CockpitType.style(36, color))),
              ],
            );
          }),
        ),
        Positioned(
          right: CockpitLayout.side,
          top: CockpitLayout.rowTop,
          height: CockpitLayout.rowHeight,
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            child: kit.range((context, r) => Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(r.value == null ? '—' : '${r.value}',
                      key: const ValueKey('cockpit-charge-range'), style: CockpitType.style(36, levelColor(r.level, p, r.approx || r.seen ? p.ash : p.bone))),
                  const SizedBox(width: 8),
                  Text('${r.unit} ${r.word}'.toUpperCase(), style: CockpitType.style(22, levelColor(r.level, p, p.ash), spacing: 1.2)),
                ],
              )),
          ),
        ),
      ],
    );
  }
}
