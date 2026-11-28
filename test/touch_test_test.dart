import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/touch_test.dart';

List<Map> data(String evt, [String cat = 'touch_test']) =>
    [for (final e in AnalyticsLogger.instance.recent(cat, evt)) e['data'] as Map];

void main() {
  setUp(AnalyticsLogger.instance.resetForTest);

  group('scoring', () {
    const trial = TapTrial(80, Offset(400, 300), edge: false);

    test('a tap inside the target is a hit, with its lean from the middle', () {
      final r = scoreTap(trial, Stroke(const Offset(420, 290), 0)..move(const Offset(422, 291), 90000), slop: 26.5);
      expect(r, containsPair('hit', true));
      expect(r, containsPair('dx', 20));
      expect(r, containsPair('dy', -10));
      expect(r, containsPair('miss', 0));
      expect(r, containsPair('slid', false));
      expect(r, containsPair('ms', 90));
    });

    test('a tap outside says by how much it missed the edge', () {
      final r = scoreTap(trial, Stroke(const Offset(460, 300), 0), slop: 26.5);
      expect(r, containsPair('hit', false));
      expect(r, containsPair('miss', 20));
    });

    test('a tap that slid past the slop is marked: the app would have called it a drag', () {
      final r = scoreTap(trial, Stroke(const Offset(400, 300), 0)..move(const Offset(440, 300), 1000), slop: 26.5);
      expect(r, containsPair('slid', true));
    });

    test('a dropped touch is never a hit', () {
      expect(scoreTap(trial, Stroke(const Offset(400, 300), 0), slop: 26.5, cancelled: true), containsPair('hit', false));
    });

    test('a swipe counts when it goes far enough, mostly the right way', () {
      Stroke stroke(Offset to) => Stroke(const Offset(600, 300), 0)..move(to, 200000);
      expect(scoreSwipe(SwipeDir.left, stroke(const Offset(400, 320))), containsPair('ok', true));
      expect(scoreSwipe(SwipeDir.left, stroke(const Offset(800, 300))), containsPair('ok', false));
      expect(scoreSwipe(SwipeDir.left, stroke(const Offset(540, 300))), containsPair('ok', false), reason: 'too short');
      expect(scoreSwipe(SwipeDir.up, stroke(const Offset(400, 200))), containsPair('ok', false), reason: 'more across than along');
    });

    test('a gap between reports mid-swipe is kept', () {
      final s = Stroke(Offset.zero, 0)
        ..move(const Offset(10, 0), 10000)
        ..move(const Offset(200, 0), 260000);
      expect(scoreSwipe(SwipeDir.right, s), containsPair('max_gap_ms', 250));
    });

    test('the plan asks for every size in the middle and in each corner, on the canvas and clear of Skip', () {
      const area = Size(1280, 712);
      const skip = Rect.fromLTWH(580, 8, 120, 64);
      final plan = tapPlan(area, keepClear: skip);
      expect(plan, hasLength(20));
      for (final size in tapSizes) {
        expect(plan.where((t) => t.size == size && !t.edge), hasLength(1));
        expect(plan.where((t) => t.size == size && t.edge), hasLength(4));
      }
      for (final t in plan) {
        expect((Offset.zero & area).contains(t.rect.topLeft) && (Offset.zero & area).contains(t.rect.bottomRight - const Offset(1, 1)), isTrue);
        expect(t.rect.overlaps(skip), isFalse);
      }
    });

    test('the summary counts hits by size and place', () {
      final s = summarise(
        taps: [
          scoreTap(trial, Stroke(const Offset(400, 300), 0), slop: 26.5),
          scoreTap(trial, Stroke(const Offset(500, 300), 0), slop: 26.5),
        ],
        drags: const [],
        swipes: const [],
      );
      expect(s['hits'], {'80': '1/2'});
      expect(s['lean_dx'], 50);
    });
  });

  group('screen', () {
    late ProviderContainer c;

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
      await tester.pump();
      c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
      await tester.pump(const Duration(seconds: 3));
      c.read(vehicleProvider.notifier).setLocked(false);
      await tester.pump(const Duration(seconds: 6));
      c.read(settingsScreenOpenProvider.notifier).open();
      c.read(touchTestOpenProvider.notifier).open();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }

    Finder k(String id) => find.byKey(ValueKey(id));

    testWidgets('a whole run: every trial is logged, then one summary', (tester) async {
      await open(tester);
      expect(find.text('Touch test'), findsOneWidget);
      await tester.tap(k('touch-test-start'));
      await tester.pump();
      // The twentieth target is the smallest, in the bottom-right corner:
      // in a debug build the dev panel's toggle lies over all of it, so the
      // test leaves it with Skip. On the scooter nothing is there.
      for (var i = 0; i < 19; i++) {
        await tester.tapAt(tester.getRect(k('touch-test-target')).topLeft + const Offset(6, 6));
        await tester.pump();
      }
      await tester.tap(k('touch-test-skip'));
      await tester.pump();
      final taps = data('tap');
      expect(taps, hasLength(19));
      expect(taps.every((e) => e['hit'] == true), isTrue);

      for (final trial in dragPlan) {
        await tester.drag(k('touch-test-knob'), Offset((trial.to - trial.from) * 800, 0), touchSlopX: 0);
        await tester.pump();
      }
      final drags = data('drag');
      expect(drags, hasLength(4));
      expect(drags.every((e) => e['grabbed'] == true && (e['end_off'] as int).abs() <= 2), isTrue);

      for (final move in const [Offset(-300, 0), Offset(300, 0), Offset(0, -200), Offset(0, 200)]) {
        await tester.dragFrom(const Offset(640, 430), move, touchSlopX: 0, touchSlopY: 0);
        await tester.pump();
      }
      expect(data('swipe'), hasLength(4));
      expect(data('swipe').map((e) => e['ok']), everyElement(isTrue));
      // The canvas asks for a longer slide than the test's default before
      // a drag begins, and what crosses that line is not scrolled.
      for (var i = 0; i < 20 && k('touch-test-row-28').evaluate().isEmpty; i++) {
        await tester.dragFrom(const Offset(640, 560), const Offset(0, -300), touchSlopY: 40);
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.ensureVisible(k('touch-test-row-28'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(k('touch-test-row-28'));
      await tester.pump();
      expect(k('touch-test-done'), findsOneWidget);
      final summary = AnalyticsLogger.instance.recent('touch_test', 'summary').single['data'] as Map;
      expect(summary['taps'], 19);
      expect(summary['swipes_ok'], '4/4');
      expect(summary['panel'], '1280x768');
      expect(summary['gloves'], false);
      expect((summary['scroll'] as Map)['reached'], true);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a miss is logged as a miss and the run moves on', (tester) async {
      await open(tester);
      await tester.tap(k('touch-test-start'));
      await tester.pump();
      final target = tester.getRect(k('touch-test-target'));
      await tester.tapAt(target.center + Offset(target.width, 0));
      await tester.pump();
      final tap = AnalyticsLogger.instance.recent('touch_test', 'tap').single['data'] as Map;
      expect(tap['hit'], false);
      expect(tap['miss'], greaterThan(0));
      expect(find.textContaining('2 / 20'), findsOneWidget);
    });

    testWidgets('Skip moves on without a trial; riding closes the screen', (tester) async {
      await open(tester);
      await tester.tap(k('touch-test-start'));
      await tester.pump();
      await tester.tap(k('touch-test-skip'));
      await tester.pump();
      expect(AnalyticsLogger.instance.recent('touch_test', 'tap'), isEmpty);
      expect(k('touch-test-knob'), findsOneWidget);
      c.read(vehicleProvider.notifier)
        ..setVehicleState(VehicleState.ready)
        ..setSideStand(false)
        ..setSpeed(20);
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(touchTestOpenProvider), isFalse);
    });
  });

  group('touches on the move', () {
    testWidgets('each is logged with its place; none while stopped', (tester) async {
      tester.view.physicalSize = const Size(1280, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
      await tester.pump();
      final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
      final v = c.read(vehicleProvider.notifier);
      await tester.pump(const Duration(seconds: 3));
      v.setLocked(false);
      await tester.pump(const Duration(seconds: 6));
      await tester.tapAt(const Offset(643, 301));
      await tester.pump();
      expect(AnalyticsLogger.instance.recent('ui', 'ride_touch'), isEmpty);

      v
        ..setVehicleState(VehicleState.ready)
        ..setSideStand(false)
        ..setSpeed(30);
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(const Offset(643, 301));
      await tester.pump();
      final touch = AnalyticsLogger.instance.recent('ui', 'ride_touch').single['data'] as Map;
      expect(touch['x'], 640);
      expect(touch['y'], 304);

    });
  });
}
