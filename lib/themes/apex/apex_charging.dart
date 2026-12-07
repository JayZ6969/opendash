// Apex's charging face, from hrishiuttekar's Flutter port of Apex
// (feat/apex-layout: _ChargeBand, _ChargeCard and the charging panel of
// apex_screen.dart), drawn from the kit's charging readout only.
import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'apex_pages.dart';
import 'apex_parts.dart';
import 'apex_theme.dart';

const _segments = 30;
const _segment = 34.0;
const _gap = 6.0;
const _bandWidth = _segments * _segment + (_segments - 1) * _gap;

class ApexChargingFace extends StatelessWidget {
  const ApexChargingFace(this.kit, {super.key});
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return Stack(
      key: const ValueKey('apex-charging'),
      children: [
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.bandTop,
          child: kit.alertShift((context, shift) => AnimatedOpacity(
                opacity: shift > 0 ? 0 : 1,
                duration: const Duration(milliseconds: 150),
                child: RepaintBoundary(child: kit.charging((context, c) => _Band(c, p))),
              )),
        ),
        Positioned(
          left: 20,
          top: ApexLayout.heroTop,
          width: 620,
          height: ApexLayout.heroHeight,
          child: RepaintBoundary(
            child: kit.charging((context, c) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(c.shownSoc == null ? '—' : '${c.shownSoc}',
                      key: const ValueKey('apex-hero'), style: ApexType.style(300, c.complete ? p.eco : p.charging, spacing: -4)),
                )),
          ),
        ),
        Positioned(
          left: 652,
          top: ApexLayout.heroTop + 190,
          width: 160,
          child: kit.charging((context, c) => Column(
                key: const ValueKey('apex-caption'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${c.tenth ?? ''}%', key: const ValueKey('apex-charge-unit'), style: ApexType.style(36, p.ash, spacing: 3)),
                  const SizedBox(height: 8),
                  if (c.complete) Text('FULL', style: ApexType.style(28, p.eco, spacing: 3)),
                ],
              )),
        ),
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.slashTop,
          width: ApexLayout.leftWidth,
          height: 14,
          child: Slant(key: const ValueKey('apex-slash'), color: ApexTheme.brandIn(p)),
        ),
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.cardTop,
          width: ApexLayout.leftWidth,
          height: ApexLayout.cardHeight,
          child: RepaintBoundary(child: kit.charging((context, c) => _Card(c, p))),
        ),
        // Not a key: the mode cannot change on the charger.
        Positioned(
          left: ApexLayout.right,
          top: ApexLayout.badgeTop,
          width: ApexLayout.rightWidth,
          height: ApexLayout.badgeHeight,
          child: kit.mode((context, m) => Slant(
                key: const ValueKey('apex-charge-badge'),
                color: m.colorIn(p),
                child: Center(child: Text(m.label, style: ApexType.style(56, p.ink, spacing: 4))),
              )),
        ),
        Positioned(left: ApexLayout.right, top: ApexLayout.panelTop, child: apexChargePages(kit)),
        Positioned(left: ApexLayout.left, top: ApexLayout.rowTop, height: ApexLayout.rowHeight, child: ApexBottomRow(kit)),
      ],
    );
  }
}

/// The battery filling, and the charger's status line with its rate.
class _Band extends StatelessWidget {
  const _Band(this.c, this.p);
  final ChargingView c;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final fill = c.complete ? p.eco : p.charging;
    final lit = c.soc == null ? 0 : (c.soc! / 100 * _segments).ceil().clamp(0, _segments);
    // The badge above already says CHARGING.
    final status = [
      if (c.statusBesideMode case final s?) s.toUpperCase(),
      if (c.notCharging) 'CHECK CHARGER CONNECTION',
      if (c.balancing) 'BALANCING CELLS',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentBar(key: const ValueKey('apex-charge-band'), colors: [for (var i = 0; i < _segments; i++) i < lit ? fill : p.slate], segment: _segment, gap: _gap, height: 40),
        const SizedBox(height: 8),
        SizedBox(
          width: _bandWidth,
          child: Row(
            children: [
              // Left of the middle, where core's connection badge sits.
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Text(status,
                        key: const ValueKey('apex-charge-status'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ApexType.style(26, c.notCharging ? p.warning : fill, spacing: 2)),
                  ),
                ),
              ),
              if (c.rateKw != null) Text('${c.rateKw} KW', key: const ValueKey('apex-charge-rate'), style: ApexType.style(28, p.bone, spacing: 1)),
            ],
          ),
        ),
      ],
    );
  }
}

/// When it will be done, what went in, when it began. A time only while
/// energy is going in.
class _Card extends StatelessWidget {
  const _Card(this.c, this.p);
  final ChargingView c;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    Widget cell(Widget child) => Expanded(child: Padding(padding: const EdgeInsets.only(top: 17), child: Align(alignment: Alignment.topLeft, child: child)));
    return ApexCell(
      key: const ValueKey('apex-charge-card'),
      palette: p,
      accent: c.complete ? p.eco : p.charging,
      height: ApexLayout.cardHeight,
      child: Row(
        children: [
          if (c.to80At != null) cell(ApexReadout(valueKey: const ValueKey('apex-charge-80'), label: '80% AT', value: c.to80At!, color: p.charging, palette: p)),
          if (c.fullAt != null) cell(ApexReadout(valueKey: const ValueKey('apex-charge-full'), label: 'FULL AT', value: c.fullAt!, color: p.charging, palette: p)),
          if (c.complete) cell(ApexReadout(valueKey: const ValueKey('apex-charge-done'), label: 'BATTERY', value: 'FULL', color: p.eco, palette: p)),
          cell(ApexReadout(valueKey: const ValueKey('apex-charge-added'), label: 'ADDED', value: c.addedKwh, unit: 'KWH', palette: p)),
          cell(ApexReadout(valueKey: const ValueKey('apex-charge-started'), label: 'STARTED', value: c.started ?? '—', size: 32, palette: p)),
        ],
      ),
    );
  }
}
