import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/services/trusted_clock.dart';
import '../helpers/stock.dart';

/// Audit 2026-11-29: "charge started" read "—" on every real scooter; only
/// the mock ever set it.
void main() {
  tearDown(TrustedClock.resetForTest);

  late ProviderContainer c;
  AidlVehicleNotifier scooter() {
    c = ProviderContainer(overrides: [
      vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity(), events: const Stream.empty(), invoke: (_, _) async => true)),
    ]);
    addTearDown(c.dispose);
    return c.read(vehicleProvider.notifier) as AidlVehicleNotifier;
  }

  String started() => c.read(vehicleProvider).chargeStartTime;

  test('plugging in stamps the time, unplugging clears it', () {
    TrustedClock.wall = () => DateTime(2026, 11, 29, 14, 32);
    final v = scooter();
    v.onEvent({'INT_VEHICLE_STATE': 3, 'INT_CHARGE_STATUS': 0});
    expect(started(), '');
    v.onEvent({'INT_VEHICLE_STATE': 6, 'INT_CHARGE_STATUS': 1});
    expect(started(), isNot(contains('before')));
    expect(started(), contains('32'));
    TrustedClock.wall = () => DateTime(2026, 11, 29, 16, 5);
    v.onEvent({'INT_BATTERY_SOC': 80});
    expect(started(), contains('32'), reason: 'the start, not the latest batch');
    v.onEvent({'INT_VEHICLE_STATE': 3, 'INT_CHARGE_STATUS': 0});
    expect(started(), '');
  });

  test('already charging when the app starts: the start is not known, only that it was before now', () {
    TrustedClock.wall = () => DateTime(2026, 11, 29, 14, 32);
    final v = scooter();
    v.onEvent({'INT_VEHICLE_STATE': 6, 'INT_CHARGE_STATUS': 1});
    expect(started(), startsWith('before '));
    expect(started(), contains('32'));
  });

  test('no time is claimed while the clock cannot be right', () {
    final v = scooter();
    v.onEvent({'INT_VEHICLE_STATE': 3, 'INT_CHARGE_STATUS': 0});
    TrustedClock.configure(firmwareBuildMs: DateTime(2024, 3, 1).millisecondsSinceEpoch, elapsedRealtimeMs: 60000);
    TrustedClock.wall = () => DateTime(2024, 3, 1, 0, 1);
    v.onEvent({'INT_VEHICLE_STATE': 6, 'INT_CHARGE_STATUS': 1});
    expect(started(), '');
  });
}
