import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/touch_watch.dart';
import 'package:opendash/widgets/overlays/toast_overlay.dart';
import 'package:opendash/widgets/overlays/touch_lost_notice.dart';

class FakeBridge implements TouchWatchBridge {
  void Function(String, Map<Object?, Object?>)? handler;
  int asked = 0;

  @override
  set onEvent(void Function(String method, Map<Object?, Object?> args)? h) => handler = h;

  @override
  void askScreens() => asked++;

  void send(String method, [Map<Object?, Object?> args = const {}]) => handler!(method, args);
}

void main() {
  late FakeBridge bridge;
  late ProviderContainer c;

  setUp(() {
    AnalyticsLogger.instance.resetForTest();
    bridge = FakeBridge();
    c = ProviderContainer(overrides: [
      touchWatchBridgeProvider.overrideWithValue(bridge),
      messagePlaceProvider.overrideWithValue((top: 636.0, centerX: 640.0)),
    ]);
    c.read(touchWatchProvider);
  });
  tearDown(() => c.dispose());

  TouchWatch watch() => c.read(touchWatchProvider.notifier);

  test('asks Android for the touchscreens once it listens', () {
    expect(bridge.asked, 1);
  });

  testWidgets('fingers Android saw and the dashboard did not, three in a row, are told and logged', (tester) async {
    for (var i = 0; i < 2; i++) {
      bridge.send('native_down');
      await tester.pump(const Duration(milliseconds: 1100));
    }
    expect(c.read(touchWatchProvider), isNull);
    bridge.send('native_down');
    await tester.pump(const Duration(milliseconds: 1100));
    expect(c.read(touchWatchProvider), TouchLoss.notReachingDashboard);
    expect(AnalyticsLogger.instance.recent('touch', 'lost').single['data'], containsPair('why', 'notReachingDashboard'));
    watch().dashboardTouched();
    expect(c.read(touchWatchProvider), isNull);
    expect(AnalyticsLogger.instance.recent('touch', 'back'), hasLength(1));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a finger both saw is no miss, in either order', (tester) async {
    for (var i = 0; i < 5; i++) {
      if (i.isEven) {
        watch().dashboardTouched();
        bridge.send('native_down');
      } else {
        bridge.send('native_down');
        await tester.pump(const Duration(milliseconds: 300));
        watch().dashboardTouched();
      }
      await tester.pump(const Duration(milliseconds: 1100));
    }
    expect(c.read(touchWatchProvider), isNull);
    expect(AnalyticsLogger.instance.recent('touch', 'lost'), isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  test('a touchscreen that was there and went is told; it coming back clears it', () {
    bridge.send('screens', {'count': 1, 'why': 'start'});
    expect(c.read(touchWatchProvider), isNull);
    bridge.send('screens', {'count': 0, 'why': 'removed'});
    expect(c.read(touchWatchProvider), TouchLoss.screenGone);
    bridge.send('screens', {'count': 1, 'why': 'added'});
    expect(c.read(touchWatchProvider), isNull);
    expect(AnalyticsLogger.instance.recent('touch', 'back').single['data'], containsPair('why', 'screenGone'));
  });

  test('a head unit that never lists a touchscreen gets no notice', () {
    bridge.send('screens', {'count': 0, 'why': 'start'});
    bridge.send('screens', {'count': 0, 'why': 'asked'});
    expect(c.read(touchWatchProvider), isNull);
  });

  testWidgets('the notice shows the reason and takes no touch', (tester) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const Directionality(textDirection: TextDirection.ltr, child: Stack(children: [TouchLostNotice()])),
    ));
    expect(find.byKey(const ValueKey('touch-lost')), findsNothing);
    bridge.send('screens', {'count': 1});
    bridge.send('screens', {'count': 0});
    await tester.pump();
    expect(find.text(TouchLostNotice.messageFor(TouchLoss.screenGone)), findsOneWidget);
    expect(find.byKey(const ValueKey('touch-lost')).hitTestable(), findsNothing);
    bridge.send('screens', {'count': 1});
    await tester.pump(const Duration(seconds: 1));
  });
}
