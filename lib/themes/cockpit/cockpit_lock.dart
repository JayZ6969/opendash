import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'cockpit_parts.dart';

/// Lock face drawn on the left side of core's lock screen.
/// Never displays a user name (`LockView` carries none).
/// The charging pill sits in a fixed-height slot at the bottom so nothing shifts.
class CockpitLockFace extends StatelessWidget {
  const CockpitLockFace(this.kit, {super.key});
  final LockKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    final w = kit.size.width;
    return kit.view((context, v) {
      final rangeColor = levelColor(v.rangeLevel, p, v.rangeDim ? p.ash : p.bone);
      final socColor = v.socSeen ? p.ash : levelColor(v.level, p, v.charge != null ? p.charging : p.bone);
      final chargeColor = v.notCharging ? p.warning : p.charging;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CockpitEmblem(color: p.brand ?? p.normal, scale: 0.72),
              const SizedBox(width: 14),
              Icon(Icons.lock_rounded, size: 22, color: p.ash),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: w,
            height: 156,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                v.time,
                key: const ValueKey('lock-time'),
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 164,
                  fontWeight: FontWeight.w800,
                  color: p.bone,
                  height: 0.92,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (v.date != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                v.date!.toUpperCase(),
                key: const ValueKey('lock-date'),
                style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 22, fontWeight: FontWeight.w600, color: p.ash, letterSpacing: 2),
              ),
            ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                v.soc == null ? '—' : '${v.soc}',
                key: const ValueKey('lock-soc'),
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 56,
                  fontWeight: FontWeight.w800,
                  color: socColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text('%', style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 24, color: p.ash)),
              const SizedBox(width: 32),
              Text(
                v.range == null ? '—' : '${v.range}',
                key: const ValueKey('lock-range'),
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 56,
                  fontWeight: FontWeight.w800,
                  color: rangeColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${v.unit} ${v.limp ? 'limp' : 'range'}'.toUpperCase(),
                key: const ValueKey('lock-range-caption'),
                style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 20, fontWeight: FontWeight.w600, color: levelColor(v.rangeLevel, p, p.ash), letterSpacing: 1.4),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CockpitSegmentedBar(key: const ValueKey('lock-battery-bar'), soc: v.soc, color: socColor, p: p, segments: 10),
          const Spacer(),
          // Reserved bottom slot so nothing shifts when charging starts/stops
          Visibility(
            visible: v.charge != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Container(
              key: const ValueKey('lock-charge-status'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: chargeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: chargeColor.withValues(alpha: 0.55)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt_rounded, size: 22, color: chargeColor),
                  const SizedBox(width: 8),
                  Text(
                    v.charge ?? '',
                    style: TextStyle(
                      fontFamily: 'Chakra Petch',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: chargeColor,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}
