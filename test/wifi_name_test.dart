import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/models/wifi_name.dart';
import 'package:opendash/providers/battery_diagnostics_provider.dart';
import 'package:opendash/providers/hhmis_mapping.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/screens/settings/sections/connectivity_section.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/analytics_transitions.dart';
import 'package:opendash/services/log_privacy.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/scooter_survey.dart';
import 'package:opendash/state/prompt_surface.dart';
import 'package:opendash/state/wifi_name_state.dart';
import 'package:opendash/widgets/status_bar/status_icons.dart';

import 'helpers/stock.dart';

const home = 'Asha Home 5G';

/// Stands in for Android's location dialog (`MainActivity.requestWifiNameAccess`).
class FakeWifiNameBridge extends WifiNameBridge {
  final methods = <String>[];
  bool answer = true;
  Completer<bool>? pending;

  @override
  Future<bool> request() {
    methods.add('request');
    return pending?.future ?? Future.value(answer);
  }

  @override
  Future<void> dismiss() async => methods.add('dismiss');
}

class _Vehicle extends VehicleNotifier {
  void put(VehicleData Function(VehicleData v) f) => state = f(state);
}

Map<String, Object?> wire({String ssid = '', int level = -1, String reason = ''}) => {'ssid': ssid, 'level': level, 'reason': reason};

void main() {
  setUp(AnalyticsLogger.instance.resetForTest);

  group('bridge key', () {
    VehicleData apply(Object? raw, [VehicleData v = const VehicleData()]) => applyHhmisUpdate(v, {'_wifiSsid': raw});

    test('name, level and reason map to the field', () {
      expect(apply(wire(ssid: home, level: 3)).wifiName, const WifiName(ssid: home, level: 3));
      expect(apply(wire(reason: 'permission')).wifiName.reason, WifiNameReason.permission);
      expect(apply(wire(reason: 'location_off')).wifiName.reason, WifiNameReason.locationOff);
      expect(apply(wire(reason: 'something new')).wifiName.reason, WifiNameReason.none);
      expect(apply(wire(level: 9)).wifiName.level, 4);
      expect(apply(wire()).wifiName.level, isNull);
    });

    test('anything else leaves the field alone and is not reported unknown', () {
      final kept = const VehicleData().copyWith(wifiName: const WifiName(ssid: home, level: 2));
      expect(apply('x', kept).wifiName, kept.wifiName);
      final unknown = <String>[];
      applyHhmisUpdate(const VehicleData(), {'_wifiSsid': wire(ssid: home)}, onUnknown: unknown.add);
      expect(unknown, isEmpty);
    });

    test('the default knows nothing and asks for nothing', () {
      expect(const VehicleData().wifiName, const WifiName());
      expect(const WifiName().known, isFalse);
      expect(const WifiName(ssid: home).toString(), isNot(contains(home)));
    });

    test('the survey keeps no text of it', () {
      expect(ScooterSurvey.shown('_wifiSsid', wire(ssid: home, level: 3)), isNull);
    });
  });

  group('log', () {
    test('LogPrivacy says whether it is known and why, never the name or the signal', () {
      expect(LogPrivacy.wifiName(const WifiName(ssid: home, level: 3)), {'known': true, 'reason': 'none'});
      expect(LogPrivacy.wifiName(const WifiName(reason: WifiNameReason.locationOff)), {'known': false, 'reason': 'location_off'});
    });

    test('wifi.ssid_known on change only; the name never reaches the analytics log', () async {
      final events = StreamController<dynamic>();
      addTearDown(events.close);
      final c = ProviderContainer(overrides: [
        vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity(), events: events.stream, invoke: (_, _) async => true)),
        platformServiceProvider.overrideWithValue(MockPlatformService()),
      ]);
      addTearDown(c.dispose);
      installAnalyticsTransitions(c);
      final n = c.read(vehicleProvider.notifier) as AidlVehicleNotifier;
      n.onEvent({'_wifi': true, '_wifiSsid': wire(reason: 'permission')});
      n.onEvent({'_wifiSsid': wire(ssid: home, level: 3)});
      n.onEvent({'_wifiSsid': wire(ssid: home, level: 1)});
      n.onEvent({'_wifiSsid': wire(ssid: 'Office', level: 2)});
      n.onEvent({'_wifiSsid': wire(reason: 'location_off')});
      await pumpEventQueue();
      expect([for (final e in AnalyticsLogger.instance.recent('wifi', 'ssid_known')) e['data']], [
        {'known': false, 'reason': 'permission'},
        {'known': true, 'reason': 'none'},
        {'known': false, 'reason': 'location_off'},
      ]);
      final all = jsonEncode(AnalyticsLogger.instance.recentDump().toList());
      expect(all, isNot(contains(home)));
      expect(all, isNot(contains('Office')));
    });
  });

  group('asking for location', () {
    late FakeWifiNameBridge bridge;
    late ProviderContainer c;
    _Vehicle v() => c.read(vehicleProvider.notifier) as _Vehicle;
    WifiNameAccess n() => c.read(wifiNameAccessProvider.notifier);

    Future<void> start({WifiName name = const WifiName(reason: WifiNameReason.permission), bool connected = true}) async {
      bridge = FakeWifiNameBridge();
      c = ProviderContainer(overrides: [
        vehicleProvider.overrideWith(_Vehicle.new),
        wifiNameBridgeProvider.overrideWithValue(bridge),
      ]);
      addTearDown(c.dispose);
      c.listen(wifiNameAccessProvider, (_, _) {});
      v().setLocked(false);
      v().put((d) => d.copyWith(wifiConnected: connected, wifiName: name, speed: 0));
      await pumpEventQueue();
    }

    test('opening Connectivity, parked and unlocked, asks once', () async {
      await start();
      n().screenOpened();
      n().screenOpened();
      await pumpEventQueue();
      expect(bridge.methods, ['request']);
      expect(AnalyticsLogger.instance.recent('wifi', 'access_ask').single['data'], {'granted': true, 'dismissed': false});
    });

    test('never asked while moving, locked, with another app in front, off Wi-Fi, or when not needed', () async {
      for (final (reason, arrange) in <(String, Future<void> Function())>[
        ('moving', () async => v().setSpeed(12)),
        ('locked', () async => v().setLocked(true)),
        ('background', () async => c.read(promptSurfaceVisibleProvider.notifier).screenShown(false)),
        ('no wifi', () async => v().put((d) => d.copyWith(wifiConnected: false))),
        ('known', () async => v().put((d) => d.copyWith(wifiName: const WifiName(ssid: home)))),
        ('location off', () async => v().put((d) => d.copyWith(wifiName: const WifiName(reason: WifiNameReason.locationOff)))),
      ]) {
        await start();
        await arrange();
        await pumpEventQueue();
        n().screenOpened();
        await pumpEventQueue();
        expect(bridge.methods, isEmpty, reason: reason);
      }
    });

    test('the dialog is taken down when the scooter moves or locks, and that is not a refusal', () async {
      for (final (reason, act) in <(String, void Function())>[
        ('moving', () => v().setSpeed(5)),
        ('locked', () => v().setLocked(true)),
      ]) {
        AnalyticsLogger.instance.resetForTest();
        await start();
        bridge.pending = Completer();
        n().screenOpened();
        await pumpEventQueue();
        act();
        await pumpEventQueue();
        expect(bridge.methods, ['request', 'dismiss'], reason: reason);
        bridge.pending!.complete(false);
        await pumpEventQueue();
        expect(c.read(wifiNameAccessProvider), isFalse, reason: reason);
        expect(AnalyticsLogger.instance.recent('wifi', 'access_ask').single['data'], {'granted': false, 'dismissed': true});
      }
    });

    test('refused: never asked again, and the row stays as it was', () async {
      await start();
      bridge.answer = false;
      n().screenOpened();
      await pumpEventQueue();
      expect(c.read(wifiNameAccessProvider), isTrue);
      n().screenOpened();
      await pumpEventQueue();
      expect(bridge.methods, ['request']);
    });
  });

  group('Connectivity row', () {
    late StreamController<dynamic> events;
    late ProviderContainer container;
    late FakeWifiNameBridge bridge;
    Finder k(String id) => find.byKey(ValueKey(id));

    setUp(() {
      events = StreamController<dynamic>();
      bridge = FakeWifiNameBridge()..answer = false;
    });
    tearDown(() {
      debugUseAidlVehicle = null;
      events.close();
    });

    Future<void> pump(WidgetTester tester) async {
      debugUseAidlVehicle = true;
      tester.view.physicalSize = const Size(1280, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const child = ConnectivitySection();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          vehicleProvider.overrideWith(() => AidlVehicleNotifier(identity: stockIdentity(), events: events.stream, invoke: (_, _) async => true)),
          batteryDiagnosticsProvider.overrideWith(BatteryDiagnosticsNotifier.new),
          platformServiceProvider.overrideWithValue(MockPlatformService()),
          wifiNameBridgeProvider.overrideWithValue(bridge),
        ],
        child: const Directionality(textDirection: TextDirection.ltr, child: SingleChildScrollView(child: child)),
      ));
      container = ProviderScope.containerOf(tester.element(find.byType(ConnectivitySection)));
      await tester.pump();
    }

    Future<void> send(WidgetTester tester, Map<String, Object?> batch) async {
      (container.read(vehicleProvider.notifier) as AidlVehicleNotifier).onEvent(batch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('known: the name and its signal bars', (tester) async {
      await pump(tester);
      await send(tester, {'_wifi': true, '_wifiSsid': wire(ssid: home, level: 3)});
      expect(find.descendant(of: k('wifi-status'), matching: find.text(home)), findsOneWidget);
      expect(find.text('Online'), findsNothing);
      expect(tester.widget<WifiIcon>(k('wifi-signal')).level, 3);
      expect(k('wifi-name-hint'), findsNothing);
    });

    testWidgets('location off: a plain reason under the row', (tester) async {
      await pump(tester);
      await send(tester, {'_wifi': true, '_wifiSsid': wire(level: 2, reason: 'location_off')});
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Turn on location to show the network name'), findsOneWidget);
    });

    testWidgets('no permission: the reason, until the rider refuses; then the row is as it was', (tester) async {
      await pump(tester);
      // Locked: shown, not asked.
      await send(tester, {'_wifi': true, '_wifiSsid': wire(reason: 'permission')});
      expect(find.text('Allow location to show the network name'), findsOneWidget);
      expect(bridge.methods, isEmpty);
      await send(tester, {'_connected': true, 'INT_VEHICLE_STATE': 3});
      container.read(wifiNameAccessProvider.notifier).screenOpened();
      await tester.pump();
      await tester.pump();
      expect(bridge.methods, ['request']);
      expect(find.text('Allow location to show the network name'), findsNothing);
      expect(find.text('Online'), findsOneWidget);
      expect(k('wifi-signal'), findsNothing);
    });

    testWidgets('simply unknown, or not connected: nothing extra', (tester) async {
      await pump(tester);
      await send(tester, {'_wifi': true, '_wifiSsid': wire()});
      expect(find.text('Online'), findsOneWidget);
      expect(k('wifi-name-hint'), findsNothing);
      await send(tester, {'_wifi': false, '_wifiSsid': wire(reason: 'permission')});
      expect(find.text('Not connected'), findsOneWidget);
      expect(k('wifi-name-hint'), findsNothing);
    });

    testWidgets('opening the section asks once when Android would hide the name', (tester) async {
      // Seeded before the section builds, as Kotlin's snapshot is.
      events.add({'_connected': true, 'INT_VEHICLE_STATE': 3, '_wifi': true, '_wifiSsid': wire(reason: 'permission')});
      await pump(tester);
      await tester.pump();
      expect(bridge.methods, ['request']);
    });
  });
}
