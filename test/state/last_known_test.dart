import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/services/trusted_clock.dart';
import 'package:opendash/state/last_known.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers/stock.dart';

/// Audit 2026-11-29: after a restart with the scooter asleep the lock screen
/// and the home ring read "—" for 45 and 66 minutes. The last values seen
/// are shown dimmed until live ones land, and are never a reading.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(() {
    PrefsService.resetForTest();
    TrustedClock.resetForTest();
  });

  ProviderContainer boot() {
    final c = ProviderContainer(overrides: [
      vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity(), events: const Stream.empty(), invoke: (_, _) async => true)),
    ]);
    addTearDown(c.dispose);
    c.listen(lastKnownProvider, (_, _) {});
    return c;
  }

  AidlVehicleNotifier scooter(ProviderContainer c) => c.read(vehicleProvider.notifier) as AidlVehicleNotifier;

  test('what was seen before a restart is shown stale until live data lands', () {
    TrustedClock.wall = () => DateTime(2026, 11, 29, 14, 32);
    final first = boot();
    scooter(first).onEvent({'INT_VEHICLE_STATE': 3, 'INT_BATTERY_SOC': 66, 'INT_VEHICLE_RANGE': 81, 'INT_VEHICLE_ODO': 1234});
    expect(first.read(staleSocProvider), isNull, reason: 'live, not stale');
    first.dispose();

    final c = boot();
    expect(c.read(lastKnownProvider).seenAtMs, DateTime(2026, 11, 29, 14, 32).millisecondsSinceEpoch);
    expect(c.read(staleSocProvider), 66);
    expect(c.read(staleRangeProvider), 81);
    expect(c.read(staleOdometerProvider), 1234);
    final v = c.read(vehicleProvider);
    expect(v.socKnown, isFalse, reason: 'a stale value is never a reading');
    expect(v.rangeKnown, isFalse);
    expect(v.odometer, 0);

    scooter(c).onEvent({'INT_VEHICLE_STATE': 3, 'INT_BATTERY_SOC': 64, 'INT_VEHICLE_RANGE': 78, 'INT_VEHICLE_ODO': 1240});
    expect(c.read(staleSocProvider), isNull);
    expect(c.read(staleRangeProvider), isNull);
    expect(c.read(staleOdometerProvider), isNull);
    expect(c.read(lastKnownProvider).soc, 64);
  });

  test('no time is recorded while the clock cannot be right', () {
    TrustedClock.configure(firmwareBuildMs: DateTime(2024, 3, 1).millisecondsSinceEpoch, elapsedRealtimeMs: 60000);
    TrustedClock.wall = () => DateTime(2024, 3, 1, 0, 1);
    final c = boot();
    scooter(c).onEvent({'INT_VEHICLE_STATE': 3, 'INT_BATTERY_SOC': 66});
    expect(c.read(lastKnownProvider).soc, 66);
    expect(c.read(lastKnownProvider).seenAtMs, isNull);
  });

  test('nothing stored, nothing shown', () {
    final c = boot();
    expect(c.read(staleSocProvider), isNull);
    expect(c.read(staleRangeProvider), isNull);
    expect(c.read(staleOdometerProvider), isNull);
  });
}
