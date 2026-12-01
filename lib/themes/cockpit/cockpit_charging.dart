import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'cockpit_gauges.dart';
import 'cockpit_parts.dart';

/// Charging face matching the Twin-chevron design:
/// twin chevrons + glowing spark indicator in place of speed + time left.
class CockpitChargingFace extends StatelessWidget {
  const CockpitChargingFace(this.kit, {super.key});
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return Stack(
      key: const ValueKey('cockpit-charging'),
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: kit.charging((context, c) {
              final frac = ((c.soc ?? 0) / 100.0).clamp(0.0, 1.0);
              return CustomPaint(
                painter: CockpitChevronPainter(
                  speedFraction: frac,
                  powerFraction: frac,
                  isRegen: true,
                  chargingMode: true,
                  modeAccent: p.charging,
                  regenColor: p.charging,
                  isLight: p.isLight,
                  ink: p.ink,
                  bone: p.bone,
                ),
              );
            }),
          ),
        ),
        // Center stack: constant ///M emblem + large spark + time left
        Positioned(
          left: 445,
          width: 390,
          top: 160,
          bottom: 52,
          child: Column(
            children: [
              CockpitEmblem(bone: p.bone),
              Expanded(
                child: kit.charging((context, c) {
                  final color = c.complete ? p.eco : (c.notCharging ? p.warning : p.charging);
                  final timeText = c.complete
                      ? 'CHARGED'
                      : (c.fullAt != null ? 'FULL AT ${c.fullAt}' : c.status.toUpperCase());
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Transform.translate(
                        offset: const Offset(0, -14),
                        child: Icon(
                          Icons.bolt_rounded,
                          key: const ValueKey('cockpit-charge-bolt'),
                          size: 144,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 6),
                      kit.chargeLimitKey(
                        Text(
                          timeText,
                          key: const ValueKey('cockpit-charge-time'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Chakra Petch',
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: p.bone,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
              Text(
                'CHG',
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: p.bone,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
        // Top-center clock (below core's 72px status strip)
        Positioned(
          left: 445,
          width: 390,
          top: 84,
          child: Center(
            child: kit.clock((context, t) => Text(
                  t,
                  style: TextStyle(
                    fontFamily: 'Chakra Petch',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: p.bone,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )),
          ),
        ),
        // Bottom-left: Segmented bar + larger battery % beside it
        Positioned(
          left: 60,
          bottom: 24,
          child: kit.charging((context, c) => Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CockpitSegmentedBar(soc: c.soc, p: p),
                  const SizedBox(width: 14),
                  Text(
                    c.soc == null ? '—%' : '${c.soc}%',
                    style: TextStyle(
                      fontFamily: 'Chakra Petch',
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: p.bone,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              )),
        ),
        // Bottom-right: Range (km) in matching 34px size
        Positioned(
          right: 60,
          bottom: 24,
          child: kit.range((context, r) => Text(
                r.value == null ? '— ${r.unit}' : '${r.value} ${r.unit}',
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: r.seen ? p.ash : p.bone,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              )),
        ),
      ],
    );
  }
}
