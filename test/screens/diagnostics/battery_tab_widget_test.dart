import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/battery_diagnostics.dart';
import 'package:opendash/providers/battery_diagnostics_provider.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/screens/diagnostics/battery_tab.dart';
import 'package:opendash/state/charge_energy_state.dart';

class _Fixed extends BatteryDiagnosticsNotifier {
  _Fixed(this.d);
  final BatteryDiagnostics d;
  @override
  BatteryDiagnostics build() => d;
}

/// The battery tab over a pack the test states, not the mock's.
void main() {
  late ProviderContainer container;
  Finder k(String id) => find.byKey(ValueKey(id));
  bool has(Finder of, String text) => find.descendant(of: of, matching: find.textContaining(text)).evaluate().isNotEmpty;

  Future<void> pumpTab(WidgetTester tester, BatteryDiagnostics d, {bool measured = true}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        batteryDiagnosticsProvider.overrideWith(() => _Fixed(d)),
        if (!measured) measuredCapacityProvider.overrideWithValue(null),
      ],
      child: const MaterialApp(home: Scaffold(body: BatteryTab())),
    ));
    container = ProviderScope.containerOf(tester.element(find.byType(BatteryTab)));
    // The peaks are learned from a state as it is set, not from the first one built.
    container.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump();
  }

  BatteryDiagnostics pack({int? rate, int? etaFast, int? etaSlow, int? cycles, double? usableKwh}) => BatteryDiagnostics.compute(
        cellVoltages: List.filled(14, 3.9),
        temps: const [],
        chargingRatePercent: rate,
        etaFastToFullMin: etaFast,
        etaSlowToFullMin: etaSlow,
        cycleCount: cycles,
        usableKwh: usableKwh,
        cellsInSeries: usableKwh == null ? null : 14,
        cellsInParallel: usableKwh == null ? null : 16,
      );

  group('capacity tile', () {
    testWidgets('the battery\'s own figure is the design capacity, and says so', (tester) async {
      await pumpTab(tester, pack(usableKwh: 3.53), measured: false);
      expect(has(k('diag-capacity'), 'Design capacity  ·  14S16P'), isTrue);
      expect(has(k('diag-capacity'), '3.53 kWh'), isTrue);
      expect(find.textContaining('Capacity (BMS)'), findsNothing);
      await tester.tap(k('diag-capacity'));
      await tester.pumpAndSettle();
      expect(find.textContaining('does not change as the pack ages'), findsOneWidget);
    });

    testWidgets('a measured capacity takes its place', (tester) async {
      await pumpTab(tester, pack(usableKwh: 3.53));
      expect(has(k('diag-capacity'), 'Capacity (measured)  ·  14S16P'), isTrue);
      expect(has(k('diag-capacity'), '3.53'), isFalse);
      await tester.tap(k('diag-capacity'));
      await tester.pumpAndSettle();
      expect(find.textContaining('measured over your own charges'), findsOneWidget);
    });
  });

  group('charge cycles tile', () {
    // The mock: 12,408 km, 180 km of range.
    testWidgets('shown when the odometer allows the count', (tester) async {
      await pumpTab(tester, pack(cycles: 312));
      expect(has(k('diag-cycles'), '312'), isTrue);
    });

    testWidgets('gone when it does not', (tester) async {
      await pumpTab(tester, pack(cycles: 9));
      expect(k('diag-cycles'), findsNothing, reason: '1,379 km a cycle');
    });
  });

  group('charge rate row', () {
    testWidgets('no rate tile for a zero rate; the times to full stay', (tester) async {
      await pumpTab(tester, pack(rate: 0, etaFast: 95, etaSlow: 210));
      container.read(vehicleProvider.notifier).setCharging(true);
      await tester.pump();
      expect(k('diag-charge-rate'), findsNothing);
      expect(has(k('diag-eta-fast'), '1h 35m'), isTrue);
      expect(has(k('diag-eta-slow'), '3h 30m'), isTrue);
    });

    testWidgets('the rate shows while charging and goes when the charger does', (tester) async {
      await pumpTab(tester, pack(rate: 45, etaFast: 95, etaSlow: 210));
      expect(k('diag-charge-rate'), findsNothing, reason: 'not charging');
      container.read(vehicleProvider.notifier).setCharging(true);
      await tester.pump();
      expect(has(k('diag-charge-rate'), '45%'), isTrue);
    });

    testWidgets('times to full only while charging', (tester) async {
      await pumpTab(tester, pack(rate: 0, etaFast: 31, etaSlow: 46));
      expect(k('diag-eta-fast'), findsNothing, reason: 'an idle pack still estimates one');
      expect(k('diag-eta-slow'), findsNothing);
      container.read(vehicleProvider.notifier).setCharging(true);
      await tester.pump();
      expect(has(k('diag-eta-fast'), '31m'), isTrue);
    });

    testWidgets('no row at all with no rate and no time to full', (tester) async {
      await pumpTab(tester, pack(rate: 0, etaFast: 0, etaSlow: 0));
      expect(k('diag-charge-rate'), findsNothing);
      expect(k('diag-eta-fast'), findsNothing);
      expect(k('diag-eta-slow'), findsNothing);
    });
  });
}
