import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/last_known.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/util/format.dart';
import 'package:opendash/widgets/gauges/battery_ring.dart';
import 'package:opendash/widgets/indicators/trip_strip.dart';
import 'package:opendash/widgets/panel/widget_panel.dart';

class _Seen extends LastKnownNotifier {
  @override
  LastKnown build() => const LastKnown(soc: 66, rangeKm: 81, odometer: 12345);
}

class _Vehicle extends VehicleNotifier {
  void put(VehicleData Function(VehicleData v) f) => state = f(state);
}

/// Audit 2026-11-29: the home ring read "—" for 66 minutes after a restart
/// while the scooter slept. The last values seen stand in, dimmed.
void main() {
  testWidgets('home ring, range and odometer show the last values seen, dimmed, until live data lands', (tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [vehicleProvider.overrideWith(_Vehicle.new), lastKnownProvider.overrideWith(_Seen.new)],
      child: const MaterialApp(home: Scaffold(body: Column(children: [SizedBox(height: 500, child: BatteryPage()), TripStrip()]))),
    ));
    final c = ProviderScope.containerOf(tester.element(find.byType(BatteryPage)));
    final v = c.read(vehicleProvider.notifier) as _Vehicle;
    v.put((s) => s.copyWith(hhmisBacked: true, socSeen: false, rangeSeen: false, odometer: 0, batterySoc: 40, range: 50));
    await tester.pump(const Duration(seconds: 1));

    BatteryRing ring() => tester.widget<BatteryRing>(find.byKey(const ValueKey('battery-ring')));
    expect(ring().soc, 66);
    expect(ring().stale, isTrue);
    final stale = tester.widget<Text>(find.byKey(const ValueKey('range-stale')));
    expect(stale.data, '81');
    expect(stale.style!.color, c.read(uiThemeProvider).ash);
    expect(find.text('${groupThousands(12345)} km'), findsOneWidget);

    v.put((s) => s.copyWith(socSeen: true, rangeSeen: true, odometer: 12400));
    await tester.pump(const Duration(seconds: 1));
    expect(ring().soc, 40);
    expect(ring().stale, isFalse);
    expect(find.byKey(const ValueKey('range-stale')), findsNothing);
    expect(find.text('${groupThousands(12400)} km'), findsOneWidget);
  });
}
