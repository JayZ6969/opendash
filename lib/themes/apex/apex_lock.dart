// Apex's lock face, from hrishiuttekar's Flutter port of Apex
// (feat/apex-layout): a LOCKED tag, the time in large condensed digits, the
// day and date, the slash, battery and range over ten segments, the
// charging line. Core draws the keys, Emergency and everything else.
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'apex_parts.dart';
import 'apex_theme.dart';

class ApexLockFace extends StatelessWidget {
  const ApexLockFace(this.kit, {super.key});
  final LockKit kit;

  /// Apex's own orange for the slash and the tag, never the SPORT accent.
  static Color accentIn(DashPalette p) => ApexTheme.brandIn(p);

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    final w = kit.size.width;
    final accent = accentIn(p);
    return kit.view((context, v) {
      final fill = v.socSeen ? p.ash : levelColor(v.level, p, v.charge != null ? p.charging : p.bone);
      final lit = v.soc == null ? 0 : (v.soc! / 10).ceil().clamp(0, 10);
      final rangeColor = levelColor(v.rangeLevel, p, v.rangeDim ? p.ash : p.bone);
      final chargeColor = v.notCharging ? p.warning : p.charging;
      return Stack(
        children: [
          Positioned(
            left: 0,
            top: 12,
            child: Row(
              key: const ValueKey('lock-apex-tag'),
              children: [
                Icon(Icons.lock_rounded, size: 26, color: accent),
                const SizedBox(width: 10),
                Text('LOCKED', style: ApexType.style(26, accent, spacing: 4)),
              ],
            ),
          ),
          Positioned(
            left: 0,
            top: 44,
            width: w,
            height: 190,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(v.time, key: const ValueKey('lock-time'), style: ApexType.style(200, p.bone)),
            ),
          ),
          if (v.date != null)
            Positioned(
              left: 4,
              top: 238,
              child: Text(v.date!.toUpperCase(), key: const ValueKey('lock-date'), style: ApexType.style(30, p.ash, spacing: 3)),
            ),
          Positioned(left: 0, top: 292, width: 600, height: 12, child: Slant(color: accent)),
          Positioned(
            left: 0,
            top: 316,
            width: w,
            height: 84,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(v.soc == null ? '—' : '${v.soc}', key: const ValueKey('lock-soc'), style: ApexType.style(80, v.socSeen ? p.ash : p.bone)),
                  Text('%', style: ApexType.style(34, p.ash)),
                  const SizedBox(width: 44),
                  Text(v.range == null ? '—' : '${v.range}', key: const ValueKey('lock-range'), style: ApexType.style(80, rangeColor)),
                  const SizedBox(width: 8),
                  Text('${v.unit} ${v.limp ? 'limp' : 'range'}'.toUpperCase(),
                      key: const ValueKey('lock-range-caption'), style: ApexType.style(30, levelColor(v.rangeLevel, p, p.ash), spacing: 2)),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 412,
            child: SegmentBar(
              key: const ValueKey('lock-apex-segments'),
              colors: [for (var i = 0; i < 10; i++) i < lit ? fill : p.slate],
              segment: 54,
              gap: 6,
              height: 26,
            ),
          ),
          if (v.charge != null)
            Positioned(
              key: const ValueKey('lock-charge-status'),
              left: 0,
              top: 460,
              child: Row(
                children: [
                  Icon(Icons.bolt_rounded, size: 26, color: chargeColor),
                  const SizedBox(width: 6),
                  Text(v.charge!.toUpperCase(), style: ApexType.style(24, chargeColor, spacing: 2)),
                ],
              ),
            ),
        ],
      );
    });
  }
}
