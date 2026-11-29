import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/settings_state.dart';

class _Vehicle extends VehicleNotifier {
  void put(VehicleData Function(VehicleData v) f) => state = f(state);
}

/// Audit 2026-11-29: on scooters whose trip meter was never reset the home
/// strip's "trip" is the whole life of the scooter, within a few km of the
/// odometer. A hint says so, parked only; nothing resets by itself.
void main() {
  late ProviderContainer container;
  _Vehicle v() => container.read(vehicleProvider.notifier) as _Vehicle;
  Finder k(String id) => find.byKey(ValueKey(id));

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [vehicleProvider.overrideWith(_Vehicle.new)], child: const OpenDashApp()));
    await tester.pump();
    container = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    v().setLocked(false);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  void lifetimeTrip() => v().put((s) => s.copyWith(odometer: 18234, tripMeter: 18230.2, mediaPlaying: false));

  testWidgets('a never-reset trip shows the hint parked, never on the move', (tester) async {
    await pumpApp(tester);
    lifetimeTrip();
    await settle(tester);
    expect(k('trip-hint'), findsOneWidget);
    expect(find.text('Trip has never been reset'), findsOneWidget);
    v().setSpeed(20);
    await settle(tester);
    expect(k('trip-hint'), findsNothing);
    expect(container.read(vehicleProvider).tripMeter, 18230.2, reason: 'never reset by itself');
    v().setSpeed(0);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(k('trip-hint'), findsOneWidget);
  });

  testWidgets('a trip that has been reset shows no hint', (tester) async {
    await pumpApp(tester);
    v().put((s) => s.copyWith(odometer: 18234, tripMeter: 42.5, mediaPlaying: false));
    await settle(tester);
    expect(k('trip-hint'), findsNothing);
  });

  testWidgets('a new scooter, trip and odometer both small, shows no hint', (tester) async {
    await pumpApp(tester);
    v().put((s) => s.copyWith(odometer: 12, tripMeter: 11.8, mediaPlaying: false));
    await settle(tester);
    expect(k('trip-hint'), findsNothing);
  });

  testWidgets('tapping the hint opens the reset question and the hint does not come back', (tester) async {
    await pumpApp(tester);
    lifetimeTrip();
    await settle(tester);
    await tester.tap(k('trip-hint'));
    await settle(tester);
    expect(container.read(tripResetProvider), isTrue);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(k('trip-hint'), findsNothing);
    expect(container.read(vehicleProvider).tripMeter, 18230.2);
  });
}
