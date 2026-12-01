import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'cockpit_gauges.dart';
import 'cockpit_parts.dart';
import 'cockpit_theme.dart' show CockpitLayout;

/// The charging face: both chevrons fill with the charge, a bolt where the
/// speed stands, and when it will be full (a tap there opens core's limit).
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
                  isRegen: false,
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
        Positioned(
          left: 0,
          right: 0,
          top: CockpitLayout.emblemTop,
          child: Center(child: CockpitEmblem(color: p.charging)),
        ),
        Positioned(
          left: CockpitLayout.centerLeft,
          width: CockpitLayout.centerWidth,
          top: CockpitLayout.speedTop,
          child: kit.charging((context, c) {
            final color = c.complete ? p.eco : (c.notCharging ? p.warning : p.charging);
            return Center(child: Icon(Icons.bolt_rounded, key: const ValueKey('cockpit-charge-bolt'), size: 144, color: color));
          }),
        ),
        Positioned(
          left: CockpitLayout.navLeft,
          width: CockpitLayout.navWidth,
          top: CockpitLayout.wordTop + 16,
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
                Text(b.soc == null ? '—%' : '${b.soc}%', key: const ValueKey('cockpit-charge-soc'), style: CockpitType.style(36, color)),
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
                  Text('${r.unit} ${r.limp ? 'LIMP' : 'RANGE'}'.toUpperCase(), style: CockpitType.style(22, levelColor(r.level, p, p.ash), spacing: 1.2)),
                ],
              )),
          ),
        ),
      ],
    );
  }
}
