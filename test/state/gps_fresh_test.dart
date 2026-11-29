import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/hhmis_mapping.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/scooter_survey.dart';
import '../helpers/stock.dart';

/// Audit 2026-11-29: STR_LOCATION_UPDATE came on every MoveOS 5 scooter,
/// every second or two while awake, and never on 4.6.14; the GPS icon was
/// hidden on every real scooter.
void main() {
  setUp(AnalyticsLogger.instance.resetForTest);

  test('a position is a fix, "0 0" (expired) and junk are not; the position is not kept', () {
    VehicleData apply(Object? raw) => applyHhmisUpdate(const VehicleData(gpsFix: false), {'STR_LOCATION_UPDATE': raw});
    expect(apply('12.9716 77.5946').gpsFix, isTrue);
    expect(apply('0 0').gpsFix, isFalse);
    expect(apply('0.0 0.0').gpsFix, isFalse);
    expect(apply('').gpsFix, isFalse);
    expect(apply('north').gpsFix, isFalse);
    expect(applyHhmisUpdate(const VehicleData(gpsFix: true), {'STR_LOCATION_UPDATE': '0 0'}).gpsFix, isFalse);
  });

  test('the survey and the unknown-key log never carry the position', () {
    expect(ScooterSurvey.shown('STR_LOCATION_UPDATE', '12.9716 77.5946'), isNull);
    fakeAsync((async) {
      final c = ProviderContainer(overrides: [
        vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity('gen1-moveos5-5.0.2'), events: const Stream.empty(), invoke: (_, _) async => true)),
      ]);
      (c.read(vehicleProvider.notifier) as AidlVehicleNotifier).onEvent({'STR_LOCATION_UPDATE': '12.9716 77.5946'});
      async.flushMicrotasks();
      expect(AnalyticsLogger.instance.recent('hhmis', 'unknown_key_seen'), isEmpty);
      for (final e in AnalyticsLogger.instance.recentDump()) {
        expect(e.toString(), isNot(contains('77.5946')));
      }
      c.dispose();
    });
  });

  test('the fix lasts while updates come and goes when they stop', () {
    fakeAsync((async) {
      final c = ProviderContainer(overrides: [
        vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity('gen1-moveos5-5.0.2'), events: const Stream.empty(), invoke: (_, _) async => true)),
      ]);
      final v = c.read(vehicleProvider.notifier) as AidlVehicleNotifier;
      bool fix() => c.read(vehicleProvider).gpsFix;
      expect(fix(), isFalse);
      v.onEvent({'STR_LOCATION_UPDATE': '12.9716 77.5946'});
      expect(fix(), isTrue);
      for (var i = 0; i < 10; i++) {
        async.elapse(const Duration(seconds: 2));
        v.onEvent({'STR_LOCATION_UPDATE': '12.9717 77.5947'});
      }
      expect(fix(), isTrue);
      async.elapse(AidlVehicleNotifier.gpsFreshFor + const Duration(milliseconds: 100));
      expect(fix(), isFalse);
      v.onEvent({'STR_LOCATION_UPDATE': '12.9716 77.5946'});
      v.onEvent({'STR_LOCATION_UPDATE': '0 0'});
      expect(fix(), isFalse);
      c.dispose();
    });
  });
}
