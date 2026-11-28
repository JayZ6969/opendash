import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/state/dtc_state.dart';
import 'package:opendash/state/riding_lockout.dart';
import 'package:opendash/state/screen_state.dart';
import 'package:opendash/state/toast_state.dart';

/// The mock with HHMIS as the declared source, so its data can go stale.
class _Live extends VehicleNotifier {
  @override
  VehicleData build() => super.build().copyWith(hhmisBacked: true, hhmisConnected: true);

  void stale(bool on) => state = state.copyWith(hhmisStale: on);
  void seen({required bool speed, required bool rpm}) => state = state.copyWith(speedSeen: speed, rpmSeen: rpm);
}

List<Map<String, Object?>> _refusals() =>
    [for (final e in AnalyticsLogger.instance.recent('safety', 'untrusted_refused')) Map<String, Object?>.from(e['data'] as Map)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(AnalyticsLogger.instance.resetForTest);

  void live(void Function(FakeAsync async, ProviderContainer c, _Live v, MockPlatformService platform) body) {
    fakeAsync((async) {
      final v = _Live();
      final platform = MockPlatformService();
      final c = ProviderContainer(overrides: [
        vehicleProvider.overrideWith(() => v),
        platformServiceProvider.overrideWithValue(platform),
      ]);
      c.listen(toastProvider, (_, _) {});
      c.listen(sessionProvider, (_, _) {});
      c.listen(ridingLockoutProvider, (_, _) {});
      v.setLocked(false);
      v.setVehicleState(VehicleState.parked);
      body(async, c, v, platform);
      c.dispose();
    });
  }

  String? toast(ProviderContainer c) => c.read(toastProvider)?.message;

  group('a speed never reported', () {
    const unseen = VehicleData(hhmisBacked: true, hhmisConnected: true, speedSeen: false, rpmSeen: false);

    test('is untrusted on an HHMIS feed, and says why', () {
      expect(unseen.speedUntrustedReason, 'speed_never_reported');
      expect(unseen.provenStopped, isFalse);
      expect(unseen.copyWith(speedSeen: true).provenStopped, isTrue);
      expect(unseen.copyWith(rpmSeen: true).provenStopped, isTrue);
      expect(unseen.copyWith(rpmSeen: true, rpm: 1).provenStopped, isFalse);
      expect(unseen.copyWith(hhmisConnected: false).speedUntrustedReason, 'disconnected');
      expect(unseen.copyWith(speedSeen: true), isNot(unseen), reason: 'the flags are part of equality');
    });

    test('the mock is trusted from the start', () {
      expect(const VehicleData().provenStopped, isTrue);
      expect(const VehicleData(hhmisBacked: true, hhmisConnected: true).provenStopped, isTrue);
    });

    test('locks out and refuses commands until it arrives, with the reason in the log', () {
      live((async, c, v, _) {
        c.listen(dtcReadProvider, (_, _) {});
        v.seen(speed: false, rpm: false);
        async.elapse(RidingLockout.grace);
        expect(c.read(ridingLockoutProvider), isTrue);
        c.read(dtcReadProvider.notifier).read();
        expect(_refusals().single, {'flow': 'dtc_read', 'reason': 'speed_never_reported'});
        v.seen(speed: true, rpm: false);
        expect(c.read(ridingLockoutProvider), isFalse);
      });
    });
  });

  group('reading the fault codes from the ECUs', () {
    test('is refused while moving: nothing goes on the bus', () {
      live((async, c, v, _) {
        c.listen(dtcReadProvider, (_, _) {});
        v.setSpeed(30);
        c.read(dtcReadProvider.notifier).read();
        expect(c.read(dtcReadProvider).loading, isFalse);
        expect(toast(c), 'Stop to read the fault codes');
      });
    });

    test('is refused on data that cannot prove a standstill', () {
      live((async, c, v, _) {
        c.listen(dtcReadProvider, (_, _) {});
        v.stale(true);
        c.read(dtcReadProvider.notifier).read();
        expect(c.read(dtcReadProvider).loading, isFalse);
        expect(toast(c), untrustedDataMessage);
        expect(_refusals().single, {'flow': 'dtc_read', 'reason': 'stale'});
      });
    });

    test('starts when stopped', () {
      live((async, c, v, _) {
        c.listen(dtcReadProvider, (_, _) {});
        c.read(dtcReadProvider.notifier).read();
        expect(c.read(dtcReadProvider).loading, isTrue);
        expect(toast(c), isNull);
      });
    });
  });
}
