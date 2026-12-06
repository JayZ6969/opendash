import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/bt_bridge.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/format_settings.dart';
import 'package:opendash/state/rider_state.dart';
import 'package:opendash/state/riding_settings.dart';
import 'package:opendash/state/screen_state.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/stock.dart';

/// HPMS as the bridge reaches it: each `riderIdentity` waits for [answer].
class _Hpms extends BtBridge {
  Completer<Object?>? pending;
  final calls = <String>[];

  void answer(String? key, String? type) => pending!.complete({'key': key, 'type': type});

  @override
  Stream<dynamic> events() => const Stream.empty();

  @override
  Future<Object?> invoke(String method, [Object? args]) {
    calls.add('$method${args == null ? '' : ' $args'}');
    if (method == 'riderIdentity') return (pending = Completer<Object?>()).future;
    return Future.value(true);
  }
}

class _Scooter {
  _Scooter(this.async) {
    AnalyticsLogger.instance.monoOverride = () => async.elapsed.inMicroseconds;
    container = ProviderContainer(overrides: [
      btBridgeProvider.overrideWithValue(hpms),
      vehicleProvider.overrideWith(() => AidlVehicleNotifier(
            identity: stockIdentity('gen1-moveos5-5.0.2'),
            events: const Stream.empty(),
            invoke: (method, args) async => true,
          )),
    ]);
    container.listen(screenStateProvider, (_, _) {});
    vehicle.onEvent({'_connected': true, 'INT_VEHICLE_STATE': 0, 'INT_VEHICLE_SPEED': 0});
    async.elapse(const Duration(seconds: 3));
  }

  final FakeAsync async;
  final hpms = _Hpms();
  late final ProviderContainer container;

  AidlVehicleNotifier get vehicle => container.read(vehicleProvider.notifier) as AidlVehicleNotifier;
  ScreenState get screen => container.read(screenStateProvider);

  void unlock() {
    vehicle.onEvent({'INT_VEHICLE_STATE': 3, 'INT_VEHICLE_ESCL_STATUS': 1, 'INT_VEHICLE_SPEED': 0});
    async.flushMicrotasks();
  }

  void lock() {
    vehicle.onEvent({'INT_VEHICLE_STATE': 0, 'INT_VEHICLE_ESCL_STATUS': 3});
    async.flushMicrotasks();
  }

  void answer(String? key, String? type) {
    hpms.answer(key, type);
    async.flushMicrotasks();
  }
}

void main() {
  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({PrefsKeys.use24h: true, PrefsKeys.brightness: 60});
    PrefsService.resetForTest();
    await PrefsService.init();
    debugUseAidlVehicle = true;
  });

  tearDown(() {
    debugUseAidlVehicle = null;
    AnalyticsLogger.instance.monoOverride = null;
    PrefsService.resetForTest();
  });

  test('the owner unlocking keeps the settings as they are, and is remembered as the owner', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      expect(s.container.read(use24HourProvider), isTrue);
      s.unlock();
      expect(s.hpms.calls, ['riderIdentity', 'riderIdentity']);
      expect(s.screen, ScreenState.locked, reason: 'held until the rider is known');
      s.answer('aa01', 'OWNER');
      expect(s.screen, ScreenState.parked);
      expect(PrefsService.rider, '');
      expect(PrefsService.getString(PrefsKeys.riderOwner, ''), 'aa01');
      expect(s.container.read(use24HourProvider), isTrue);
    });
  });

  test('another rider gets their own settings before the dash shows, starting from the owner\'s', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      s.unlock();
      s.answer('aa01', 'OWNER');
      s.lock();
      s.unlock();
      s.answer('bb02', 'SECONDARY');
      expect(PrefsService.rider, 'bb02');
      expect(s.container.read(use24HourProvider), isTrue, reason: 'a copy of the owner\'s');
      expect(s.screen, ScreenState.locked, reason: 'held while the new look eases in');
      async.elapse(RiderNotifier.settle);
      expect(s.screen, ScreenState.parked);

      s.container.read(use24HourProvider.notifier).set(false);
      s.lock();
      s.unlock();
      s.answer('aa01', 'OWNER');
      expect(s.container.read(use24HourProvider), isTrue, reason: 'the owner\'s own');
      s.lock();
      s.unlock();
      s.answer('bb02', 'SECONDARY');
      expect(s.container.read(use24HourProvider), isFalse, reason: 'the rider\'s own');
    });
  });

  test('at each bind HPMS is asked once, locked or not, without holding anything', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      expect(s.hpms.calls, ['riderIdentity']);
      expect(s.container.read(riderProvider), isFalse);
      s.answer('bb02', 'SECONDARY');
      expect(PrefsService.rider, 'bb02', reason: 'HPMS\'s current rider is the last one to unlock');
      expect(s.screen, ScreenState.locked);
    });
  });

  test('a rider that cannot be read leaves the settings and lets the dash show after the hold', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      s.unlock();
      expect(s.screen, ScreenState.locked);
      async.elapse(RiderNotifier.holdMax);
      expect(s.screen, ScreenState.parked);
      s.answer(null, null);
      expect(PrefsService.rider, '');
    });
  });

  test('the brightness the scooter already replayed for the new rider is kept', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      s.unlock();
      s.answer('aa01', 'OWNER');
      s.lock();
      s.unlock();
      s.vehicle.onEvent({'INT_VEHICLE_BRIGHTNESS': 25});
      async.flushMicrotasks();
      s.answer('bb02', 'SECONDARY');
      expect(s.container.read(brightnessProvider), 25);
      expect(PrefsService.getInt(PrefsKeys.brightness, 0), 25);
    });
  });

  test('riding switches the scooter replayed before the switch win over the stored ones', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      s.container.listen(ridingSettingsProvider, (_, _) {});
      s.unlock();
      s.answer('aa01', 'OWNER');
      s.lock();
      s.unlock();
      final before = s.container.read(ridingSettingsProvider).isOn(RidingFeature.smartDrl);
      s.vehicle.onEvent({'BOOL_SMART_DRL_PERSIST_TOGGLE_STAT': !before});
      async.flushMicrotasks();
      s.answer('bb02', 'SECONDARY');
      expect(s.container.read(ridingSettingsProvider).isOn(RidingFeature.smartDrl), !before);
    });
  });

  test('nothing about the rider reaches the log but whether it was the owner', () {
    fakeAsync((async) {
      final s = _Scooter(async);
      s.unlock();
      s.answer('bb02', 'SECONDARY');
      final lines = AnalyticsLogger.instance.recent('rider', 'check');
      expect(lines, isNotEmpty);
      expect(lines.toString(), isNot(contains('bb02')));
      expect(lines.toString(), isNot(contains('SECONDARY')));
    });
  });
}
