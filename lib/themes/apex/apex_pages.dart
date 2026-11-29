// Apex's panel pages, from hrishiuttekar's Flutter port of Apex
// (feat/apex-layout, apex_panel.dart), drawn from the kit's readouts only.
import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'apex_parts.dart';
import 'apex_theme.dart';

/// The flat cell every page sits in.
class _Page extends StatelessWidget {
  const _Page({required this.id, required this.palette, required this.child});
  final String id;
  final DashPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) => ApexCell(
        key: ValueKey(id),
        palette: palette,
        padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
        child: child,
      );
}

/// The ride's pages: battery, performance, today.
Widget apexRidePages(ClusterKit kit) {
  final p = kit.palette;
  return kit.pages(
    id: 'apex-panel',
    size: const Size(ApexLayout.rightWidth, ApexLayout.panelHeight),
    dot: (context, on) => ApexDot(active: on, on: ApexTheme.brandIn(p), off: p.slate),
    children: [_BatteryPage(kit), _PerformancePage(kit), _TodayPage(kit)],
  );
}

/// The charger's pages: the charge, range by mode, history.
Widget apexChargePages(ClusterKit kit) {
  final p = kit.palette;
  return kit.pages(
    id: 'apex-charge-panel',
    size: const Size(ApexLayout.rightWidth, ApexLayout.panelHeight),
    dot: (context, on) => ApexDot(active: on, on: ApexTheme.brandIn(p), off: p.slate),
    children: [_ChargePage(kit), _RangesPage(kit), _HistoryPage(kit)],
  );
}

/// Battery and range, the ten segments, the time.
class _BatteryPage extends StatelessWidget {
  const _BatteryPage(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return _Page(
      id: 'apex-battery',
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          kit.battery((context, b) {
            final fill = levelColor(b.level, p, b.charging ? p.charging : p.bone);
            final lit = b.soc == null ? 0 : (b.soc! / 10).ceil().clamp(0, 10);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(b.soc == null ? '—' : '${b.soc}', key: const ValueKey('apex-soc'), style: ApexType.style(96, fill)),
                    Text('%', style: ApexType.style(36, p.ash)),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentBar(colors: [for (var i = 0; i < 10; i++) i < lit ? fill : p.slate], segment: 31, gap: 6, height: 24),
              ],
            );
          }),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: kit.range((context, r) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(r.value == null ? '—' : '${r.value}',
                            key: const ValueKey('apex-range'), style: ApexType.style(56, r.limp ? p.warning : (r.approx ? p.ash : p.bone))),
                        const SizedBox(width: 8),
                        Text('${r.unit} ${r.limp ? 'LIMP' : 'RANGE'}', maxLines: 1, style: ApexType.style(26, r.limp ? p.warning : p.ash, spacing: 2)),
                      ],
                    ))),
              ),
              const SizedBox(width: 8),
              kit.clock((context, t) => Text(t, key: const ValueKey('apex-clock'), style: ApexType.style(36, p.bone, spacing: 1))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Power against what this scooter has reported, torque, rpm and the four
/// temperatures that derate it. Temperatures not known read a dash.
class _PerformancePage extends StatelessWidget {
  const _PerformancePage(this.kit);
  final ClusterKit kit;

  static const _segments = 16;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    Widget temp(String id, String label, TempView t, String unit) => Expanded(
          child: ApexReadout(
            valueKey: ValueKey('apex-temp-$id'),
            label: label,
            value: t.text ?? '—',
            unit: t.text == null ? null : unit,
            size: 36,
            color: t.text == null ? p.ash : levelColor(t.level, p, p.bone),
            labelColor: t.level == Level.normal ? null : levelColor(t.level, p, p.ash),
            palette: p,
          ),
        );
    return _Page(
      id: 'apex-performance',
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ApexPageTitle('PERFORMANCE', color: ApexTheme.brandIn(p)),
          const SizedBox(height: 8),
          kit.power((context, pw) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: ApexReadout(
                          key: const ValueKey('apex-perf-power'),
                          label: pw.regen ? 'REGEN' : 'POWER',
                          labelColor: pw.regen ? p.charging : null,
                          value: pw.kw.abs().toStringAsFixed(1),
                          unit: 'KW',
                          palette: p,
                        ),
                      ),
                      Expanded(
                        flex: 7,
                        child: kit.motor((context, m) => Row(children: [
                              Expanded(flex: 3, child: ApexReadout(key: const ValueKey('apex-perf-torque'), label: 'TORQUE', value: m.torque, unit: 'NM', palette: p)),
                              Expanded(flex: 4, child: ApexReadout(key: const ValueKey('apex-perf-rpm'), label: 'RPM', value: m.rpm, palette: p)),
                            ])),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentBar(
                    key: const ValueKey('apex-perf-bar'),
                    colors: [
                      for (var i = 0; i < _segments; i++)
                        i >= (pw.fraction.abs() * _segments).round()
                            ? p.slate
                            : pw.fraction < 0
                                ? p.charging
                                : i >= 14
                                    ? p.critical
                                    : i >= 10
                                        ? ApexTheme.brandIn(p)
                                        : p.bone,
                    ],
                    segment: 19,
                    gap: 4,
                    height: 12,
                  ),
                ],
              )),
          const Spacer(),
          kit.motor((context, m) => Row(children: [
                temp('motor', 'MOTOR', m.motor, m.tempUnit),
                temp('controller', 'MCU', m.controller, m.tempUnit),
                temp('bms', 'BMS', m.bms, m.tempUnit),
                temp('pack', 'PACK', m.pack, m.tempUnit),
              ])),
        ],
      ),
    );
  }
}

/// This ride, then the scooter's own day counters, and the day by mode.
class _TodayPage extends StatelessWidget {
  const _TodayPage(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return _Page(
      id: 'apex-today',
      palette: p,
      child: kit.today((context, t) {
        Widget cell(String id, String label, String value, String unit, {Color? color}) => Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ApexReadout(valueKey: ValueKey('apex-today-$id'), label: label, value: value, unit: unit, size: 36, color: color, palette: p),
                ),
              ),
            );
        // The ride since the motor came on is not the day: its own label,
        // apart from the day's figures under the title.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                ApexPageTitle('TODAY', color: ApexTheme.brandIn(p)),
                const Spacer(),
                if (t.efficiency != null) ...[
                  Text(t.efficiency!, key: const ValueKey('apex-today-efficiency'), style: ApexType.style(28, p.bone)),
                  const SizedBox(width: 4),
                  Text(t.efficiencyUnit, style: ApexType.style(20, p.ash, spacing: 1)),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(children: [
              cell('ride', 'THIS RIDE', t.rideDistance, t.distanceUnit),
              cell('distance', 'DISTANCE', t.distance, t.distanceUnit),
              cell('top', 'TOP', t.top, t.speedUnit),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              cell('used', 'USED', t.used, 'KWH'),
              cell('regen', 'REGEN', t.regen, t.distanceUnit, color: p.charging),
              cell('avg', 'AVG', t.average, t.speedUnit),
            ]),
            const Spacer(),
            Row(
              children: [
                for (final m in t.modes)
                  Expanded(
                    child: Padding(
                      key: ValueKey('apex-mode-${m.mode?.name ?? 'custom'}'),
                      padding: const EdgeInsets.only(right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LayoutBuilder(
                            builder: (context, c) => Stack(children: [
                              Container(height: 6, color: p.slate),
                              Container(height: 6, width: c.maxWidth * m.fraction, color: m.colorIn(p)),
                            ]),
                          ),
                          const SizedBox(height: 4),
                          Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ApexType.style(20, m.colorIn(p), spacing: 1)),
                          Text(m.distance, style: ApexType.style(28, p.bone)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// Range and pack heat, the charger, and its limit where it has one.
class _ChargePage extends StatelessWidget {
  const _ChargePage(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return _Page(
      id: 'apex-charge-info',
      palette: p,
      child: kit.charging((context, c) {
        Widget cell(Widget child, {Color? accent}) => Container(
              height: 80,
              padding: const EdgeInsets.only(left: 14),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(border: Border(left: BorderSide(color: accent ?? p.slate, width: 4))),
              child: child,
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ApexPageTitle('CHARGE', color: ApexTheme.brandIn(p)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: kit.range((context, r) => ApexReadout(
                      key: const ValueKey('apex-charge-range'),
                      label: 'RANGE',
                      value: r.value == null ? '—' : '${r.value}',
                      unit: r.unit,
                      size: 64,
                      color: r.approx ? p.ash : p.bone,
                      palette: p,
                    )),
              ),
              Expanded(
                child: ApexReadout(
                  key: const ValueKey('apex-charge-pack'),
                  label: 'PACK',
                  value: c.pack.text ?? '—',
                  unit: c.pack.text == null ? null : c.tempUnit,
                  size: 64,
                  color: c.pack.text == null ? p.ash : levelColor(c.pack.level, p, p.bone),
                  palette: p,
                ),
              ),
            ]),
            const Spacer(),
            Row(children: [
              Expanded(
                child: cell(ApexReadout(
                  key: const ValueKey('apex-charge-charger'),
                  label: 'CHARGER',
                  value: switch (c.charger) { ChargerKind.hyper => 'HYPER', ChargerKind.boost => 'BOOST', ChargerKind.standard => 'STANDARD' },
                  size: 36,
                  palette: p,
                )),
              ),
              if (c.limit != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: kit.chargeLimitKey(cell(
                    ApexReadout(
                      key: const ValueKey('apex-charge-limit'),
                      label: 'LIMIT · EDIT',
                      labelColor: ApexTheme.brandIn(p),
                      value: c.limit! >= 100 ? 'NONE' : '${c.limit}%',
                      size: 36,
                      palette: p,
                    ),
                    accent: ApexTheme.brandIn(p),
                  )),
                ),
              ],
            ]),
          ],
        );
      }),
    );
  }
}

/// What a full battery is worth in each mode the scooter has.
class _RangesPage extends StatelessWidget {
  const _RangesPage(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return _Page(
      id: 'apex-ranges',
      palette: p,
      child: kit.charging((context, c) {
        final row = c.ranges.length > 4 ? 36.0 : 44.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ApexPageTitle('RANGE BY MODE', color: ApexTheme.brandIn(p)),
            const SizedBox(height: 8),
            for (final r in c.ranges)
              Padding(
                key: ValueKey('apex-range-${r.mode?.name ?? 'custom'}'),
                padding: const EdgeInsets.only(bottom: 4),
                child: SizedBox(
                  height: row,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 160,
                        height: row - 4,
                        child: Slant(
                          color: r.colorIn(p),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ApexType.style(22, p.ink, spacing: 2)),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(r.value, style: ApexType.style(row - 6, p.bone)),
                      const SizedBox(width: 8),
                      SizedBox(width: 44, child: Text(c.distanceUnit, style: ApexType.style(20, p.ash, spacing: 1))),
                    ],
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

/// The last five sessions.
class _HistoryPage extends StatelessWidget {
  const _HistoryPage(this.kit);
  final ClusterKit kit;

  static const _cols = [86.0, 114.0, 104.0, 72.0];

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return _Page(
      id: 'apex-history',
      palette: p,
      child: kit.chargeHistory((context, rows) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ApexPageTitle('CHARGE HISTORY', color: ApexTheme.brandIn(p)),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Expanded(child: Center(child: Text('NO SESSIONS YET', style: ApexType.style(24, p.ash, spacing: 2))))
              else ...[
                Row(children: [
                  for (final (i, h) in const ['DATE', 'BATTERY', 'ENERGY', 'TIME'].indexed)
                    SizedBox(width: _cols[i], child: Text(h, style: ApexType.style(20, p.ash, spacing: 1))),
                ]),
                const SizedBox(height: 4),
                for (final (i, r) in rows.indexed)
                  SizedBox(
                    key: ValueKey('apex-history-$i'),
                    height: 33,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        SizedBox(width: _cols[0], child: Text(r.date.toUpperCase(), style: ApexType.style(28, p.ash))),
                        SizedBox(width: _cols[1], child: Text('${r.from}–${r.to}%', style: ApexType.style(28, p.bone))),
                        SizedBox(
                          width: _cols[2],
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [Text(r.kwh, style: ApexType.style(28, p.charging)), Text(' KWH', style: ApexType.style(20, p.ash))],
                          ),
                        ),
                        SizedBox(
                          width: _cols[3],
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [Text('${r.minutes}', style: ApexType.style(28, p.bone)), Text(' MIN', style: ApexType.style(20, p.ash))],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          )),
    );
  }
}
