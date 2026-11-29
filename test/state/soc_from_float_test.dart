import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import '../helpers/stock.dart';

/// Audit 2026-11-29: one scooter had FLOAT_BATTERY_OVERALL_SOC for 45 min
/// after a restart and no INT_BATTERY_SOC; the lock screen read "—".
void main() {
  late ProviderContainer c;
  AidlVehicleNotifier scooter() {
    c = ProviderContainer(overrides: [
      vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity(), events: const Stream.empty(), invoke: (_, _) async => true)),
    ]);
    addTearDown(c.dispose);
    return c.read(vehicleProvider.notifier) as AidlVehicleNotifier;
  }

  test('the raw float alone gives its floor', () {
    final v = scooter();
    v.onEvent({'INT_VEHICLE_STATE': 3});
    expect(c.read(vehicleProvider).socKnown, isFalse);
    v.onEvent({'FLOAT_BATTERY_OVERALL_SOC': 63.8});
    expect(c.read(vehicleProvider).socKnown, isTrue);
    expect(c.read(vehicleProvider).batterySoc, 63);
    v.onEvent({'FLOAT_BATTERY_OVERALL_SOC': 62.9});
    expect(c.read(vehicleProvider).batterySoc, 62);
  });

  test('once the integer has come, the float no longer moves the SoC', () {
    final v = scooter();
    v.onEvent({'INT_VEHICLE_STATE': 3, 'FLOAT_BATTERY_OVERALL_SOC': 63.8});
    v.onEvent({'INT_BATTERY_SOC': 66});
    expect(c.read(vehicleProvider).batterySoc, 66);
    v.onEvent({'FLOAT_BATTERY_OVERALL_SOC': 61.2});
    expect(c.read(vehicleProvider).batterySoc, 66);
    expect(c.read(vehicleProvider).rawBatterySoc, closeTo(61.2, 0.01));
  });
}
