import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/battery_diagnostics.dart';
import 'package:opendash/screens/diagnostics/battery_tab.dart';
import 'package:opendash/screens/diagnostics/diag_info.dart';
import 'package:opendash/state/battery_health_state.dart';
import 'package:opendash/theme/colors.dart';

/// The rider's pack: average 4.132 V, 5 mV spread, charge-end 4130 mV.
final full = BatteryDiagnostics.compute(
  cellVoltages: [for (var i = 0; i < 14; i++) 4.129 + (i % 6) * 0.001],
  temps: const [],
  chargeEndCellMv: 4130,
);

void main() {
  test('a motor or MCU tile of exactly 0 with the motor off is unknown', () {
    const temps = [
      PackTemperature(label: 'Pack 1', tempC: 0),
      PackTemperature(label: 'MCU', tempC: 0),
      PackTemperature(label: 'Motor', tempC: 0),
    ];
    expect([for (final t in heatmapTemps(temps, motorOn: false)) t.tempC], [0, null, null]);
    expect([for (final t in heatmapTemps(temps, motorOn: true)) t.tempC], [0, 0, 0]);
    expect(heatmapTemps(const [PackTemperature(label: 'Motor', tempC: 31)], motorOn: false).single.tempC, 31);
  });

  group('balance tile', () {
    test('reads even when the pack is balanced', () {
      final t = balanceTile(BatteryDiagnostics.compute(cellVoltages: List.filled(14, 3.9), temps: const []));
      expect((t.label, t.value, t.color), ('Balance', 'Even', DashColors.eco));
    });

    test('reads uneven amber once a cell strays past 20mV', () {
      final t = balanceTile(BatteryDiagnostics.compute(
          cellVoltages: [...List.filled(13, 3.880), 3.920], temps: const []));
      expect((t.label, t.value, t.color), ('Balance', 'Uneven', DashColors.warning));
    });

    test('flips to a red over-max callout naming the worst cell', () {
      final t = balanceTile(BatteryDiagnostics.compute(
          cellVoltages: [...List.filled(13, 4.300), 4.305], temps: const [], chargeEndCellMv: 4200));
      expect(t.color, DashColors.critical);
      expect(t.label, contains('14'), reason: 'names the worst over cell');
      expect(t.value, contains('4.305'));
    });

    test('a full pack at charge-end is even and green, never "over"', () {
      final t = balanceTile(full);
      expect((t.label, t.value, t.color), ('Balance', 'Even', DashColors.eco));
    });
  });

  group('pack summary', () {
    BatteryDiagnostics pack(List<double> cells, {double? current}) =>
        BatteryDiagnostics.compute(cellVoltages: cells, temps: const [], chargeEndCellMv: 4130, batteryCurrent: current);

    test('a balanced pack says so, with its spread', () {
      expect(packSummary(full), (text: 'Cells balanced · spread 5 mV', color: DashColors.eco));
    });

    test('a cell past 20 mV from the rest is slightly uneven', () {
      expect(packSummary(pack([...List.filled(13, 3.880), 3.920])),
          (text: 'Cells slightly uneven · spread 40 mV', color: DashColors.warning));
    });

    test('from the advisory spread on, uneven: at rest or under load', () {
      final cells = [...List.filled(13, 3.900), 3.900 - BatteryHealthNotifier.driftSpreadMv / 1000];
      expect(packSummary(pack(cells, current: -2)), (text: 'Cells uneven · spread 60 mV at rest', color: DashColors.warning));
      expect(packSummary(pack(cells, current: -40)),
          (text: 'Cells uneven · spread 60 mV under load', color: DashColors.warning));
      expect(packSummary(pack(cells))!.text, 'Cells uneven · spread 60 mV');
    });

    test('a true over-voltage is named in red', () {
      expect(packSummary(pack([...List.filled(13, 4.100), 4.190])),
          (text: 'Cell 14 over-voltage · 4.190 V', color: DashColors.critical));
    });

    test('nothing to say before any cell has reported', () {
      expect(packSummary(pack(const [])), isNull);
    });
  });

  group('charge rate', () {
    BatteryDiagnostics rate(int? r) => BatteryDiagnostics.compute(cellVoltages: const [], temps: const [], chargingRatePercent: r);

    test('is shown only while charging and above zero', () {
      expect(chargeRateShown(rate(45), charging: true), 45);
      expect(chargeRateShown(rate(45), charging: false), isNull);
      expect(chargeRateShown(rate(0), charging: true), isNull);
      expect(chargeRateShown(rate(null), charging: true), isNull);
    });
  });

  group('charge cycles', () {
    BatteryDiagnostics cycles(int? n) => BatteryDiagnostics.compute(cellVoltages: const [], temps: const [], cycleCount: n);
    int? shown(int? n, int odometerKm, int peakRangeKm) =>
        cycleCountShown(cycles(n), odometerKm: odometerKm, peakRangeKm: peakRangeKm);

    test('a count the distance ridden allows is shown (Gen 3, 2026-11-29)', () {
      expect(shown(64, 6518, 190), 64);
      expect(shown(19, 3003, 190), 19);
    });

    test('a count that would mean several full ranges per charge is not (Gen 1, 2026-11-29)', () {
      expect(shown(25, 33680, 180), isNull, reason: '1,347 km a cycle');
      expect(shown(76, 42655, 180), isNull, reason: '561 km a cycle');
    });

    test('nothing is shown when it cannot be judged', () {
      expect(shown(64, 0, 190), isNull, reason: 'no odometer yet');
      expect(shown(64, 6518, 0), isNull, reason: 'no range reported yet');
      expect(shown(0, 6518, 190), isNull);
      expect(shown(null, 6518, 190), isNull);
    });

    test('the explanation does not promise a lifetime count', () {
      expect(infoFor('cycles')!.description, isNot(contains('Lifetime')));
      expect(infoFor('cycles')!.description, contains('distance'));
    });
  });

  group('diag info', () {
    test('the balance text no longer calls charge-end a limit', () {
      expect(infoFor('balance')!.description, isNot(contains('past the BMS’s charge-end')));
      expect(infoFor('balance')!.description, contains('full'));
    });
    test('confidence has a plain-language explanation', () {
      expect(infoFor('confidence')!.description, contains('True range'));
    });
    test('the balancing resistor carries its healthy range', () {
      expect(infoFor('balancing-temp')!.range, contains('20'));
    });
    test('temp labels map to their info id, incl. the mock Controller alias', () {
      expect(tempInfoId('MCU'), 'mcu-temp');
      expect(tempInfoId('Controller'), 'mcu-temp');
      expect(tempInfoId('Balancing'), 'balancing-temp');
      expect(tempInfoId('Pack 1'), isNull);
    });
  });

  group('eta label', () {
    test('formats minutes as hours and minutes', () {
      expect(etaLabel(210), '3h 30m');
      expect(etaLabel(45), '45m');
      expect(etaLabel(60), '1h 0m');
    });

    test('is a dash when unknown or zero', () {
      expect(etaLabel(null), '—');
      expect(etaLabel(0), '—');
    });
  });
}
