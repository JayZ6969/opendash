import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/format_settings.dart';
import 'package:opendash/state/range_readout.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/state/trip_readout.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/themes/apex/apex_pages.dart';
import 'package:opendash/themes/engine/core_kit.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../conformance/support.dart';

// Classic and Apex show battery and range only on their panel's first page,
// which goes back there only on lock: off it, both ride beside the trip
// (owner, 2026-12-05). Never twice, and never on a theme without a panel.

const asideKey = {'classic': 'battery-aside', 'apex': 'apex-battery-aside'};

String shownUnder(WidgetTester tester, String key) => [
      for (final e in find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(RichText)).evaluate())
        (e.widget as RichText).text.toPlainText(),
    ].join();

Color colourOf(WidgetTester tester, String key, String text) => (find
        .descendant(of: find.byKey(ValueKey(key)), matching: find.byType(RichText))
        .evaluate()
        .map((e) => e.widget as RichText)
        .firstWhere((t) => t.text.toPlainText() == text)
        .text
        .style!
        .color)!;

Future<void> toPage(Dash d, String theme, int page) async {
  if (theme == 'classic') {
    d.container.read(widgetPageProvider.notifier).set(page);
  } else {
    await d.tester.tap(find.byKey(ValueKey('$apexPanelId-dot-$page')));
  }
  await d.settle();
}

void main() {
  setUpAll(loadDashFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  group('when core shows it', () {
    ProviderContainer boot(DashSkin skin) {
      final c = ProviderContainer(overrides: [chosenSkinProvider.overrideWithValue(skin)]);
      addTearDown(c.dispose);
      return c;
    }

    test('Classic: off the battery page only; back on it at a lock', () {
      final c = boot(themeById('classic'));
      c.read(vehicleProvider.notifier).setLocked(false);
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
      c.read(widgetPageProvider.notifier).set(1);
      expect(c.read(batteryAsideViewProvider).shown, isTrue);
      c.read(widgetPageProvider.notifier).set(2);
      expect(c.read(batteryAsideViewProvider).shown, isTrue);
      c.read(vehicleProvider.notifier).setLocked(true);
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
    });

    test("a theme's own pages: by the page they say they show, the first while none are up", () {
      final c = boot(themeById('apex'));
      final owner = Object();
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
      c.read(clusterPageShownProvider.notifier).show(apexPanelId, owner, 2);
      expect(c.read(batteryAsideViewProvider).shown, isTrue);
      c.read(clusterPageShownProvider.notifier).show(apexPanelId, owner, 0);
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
      c.read(clusterPageShownProvider.notifier).show(apexPanelId, owner, 1);
      // Pages that went said so after new ones came: the new ones count.
      final next = Object();
      c.read(clusterPageShownProvider.notifier).show(apexPanelId, next, 0);
      c.read(clusterPageShownProvider.notifier).gone(apexPanelId, owner);
      expect(c.read(clusterPageShownProvider)[apexPanelId], (next, 0));
      c.read(clusterPageShownProvider.notifier).gone(apexPanelId, next);
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
    });

    test('Classic widget pages on another theme say nothing to it', () {
      final c = boot(themeById('apex'));
      c.read(widgetPageProvider.notifier).set(2);
      expect(c.read(batteryAsideViewProvider).shown, isFalse);
    });

    test('a theme with no panel pages never gets it', () {
      for (final id in ['pulse', 'cockpit']) {
        final c = boot(themeById(id));
        c.read(widgetPageProvider.notifier).set(2);
        c.read(clusterPageShownProvider.notifier).show(apexPanelId, Object(), 2);
        expect(c.read(batteryAsideViewProvider).shown, isFalse, reason: id);
      }
    });
  });

  group('what it says', () {
    final p = themeById('classic').defaultNight.palette;
    BatteryAsideView view(BatteryView b, RangeView r) => BatteryAsideView(shown: true, battery: b, range: r);
    const range = RangeView(value: 83, unit: 'KM', approx: false, limp: false);

    test('figures, or a dash: never a false 0', () {
      expect(view(const BatteryView(soc: 82, level: Level.normal, charging: false), range).socText, '82%');
      expect(view(const BatteryView(soc: 82, level: Level.normal, charging: false), range).rangeText, '83');
      final unknown = view(const BatteryView(soc: null, level: Level.normal, charging: false), const RangeView(value: null, unit: 'KM', approx: false, limp: false));
      expect(unknown.socText, '—');
      expect(unknown.rangeText, '—');
      expect(unknown.socColorIn(p), p.ash);
      expect(unknown.rangeColorIn(p), p.ash);
    });

    test('coloured by level as the gauge: warning at 20 and under, critical under 10, charging, last seen dimmed', () {
      Color soc(BatteryView b) => view(b, range).socColorIn(p);
      expect(soc(const BatteryView(soc: 82, level: Level.normal, charging: false)), p.bone);
      expect(soc(const BatteryView(soc: 20, level: Level.warning, charging: false)), p.warning);
      expect(soc(const BatteryView(soc: 9, level: Level.critical, charging: false)), p.critical);
      expect(soc(const BatteryView(soc: 60, level: Level.normal, charging: true)), p.charging);
      expect(soc(const BatteryView(soc: 60, level: Level.normal, charging: false, seen: true)), p.ash);
    });

    test('the range dimmed while rough or last seen, critical in limp', () {
      final b = const BatteryView(soc: 50, level: Level.normal, charging: false);
      expect(view(b, range).rangeColorIn(p), p.bone);
      expect(view(b, const RangeView(value: 85, unit: 'KM', approx: true, limp: false)).rangeColorIn(p), p.ash);
      expect(view(b, const RangeView(value: 85, unit: 'KM', approx: false, limp: false, seen: true)).rangeColorIn(p), p.ash);
      expect(view(b, const RangeView(value: 12, unit: 'KM', approx: false, limp: true)).rangeColorIn(p), p.critical);
    });

    test("never the scooter's own estimate a tap on the range peeks at", () {
      fakeAsync((async) {
        final c = ProviderContainer(overrides: [chosenSkinProvider.overrideWithValue(themeById('classic'))]);
        addTearDown(c.dispose);
        c.listen(rangeViewProvider, (_, _) {});
        c.listen(batteryAsideViewProvider, (_, _) {});
        final learned = c.read(batteryAsideViewProvider).range;
        c.read(rangePeekProvider.notifier).tap();
        expect(c.read(rangeViewProvider).peek, isTrue);
        expect(c.read(batteryAsideViewProvider).range, learned);
        async.elapse(RangePeek.showFor);
      });
    });
  });

  for (final theme in ['classic', 'apex']) {
    group('$theme on the dash', () {
      for (final profile in profiles) {
        testWidgets('beside the trip off the battery page, gone on it, at ${profile.name}', (tester) async {
          final d = await Dash.boot(tester, profile, theme: themeById(theme));
          d.vehicle
            ..setVehicleState(VehicleState.ready)
            ..setBattery(82);
          await d.settle();
          final key = asideKey[theme]!;
          expect(d.rect(key), isNull, reason: 'the battery page is up');

          await toPage(d, theme, 2);
          expect(d.rect(key), isNotNull);
          final range = d.container.read(rangeViewProvider).value;
          final unit = theme == 'classic' ? 'km' : 'KM';
          expect(shownUnder(tester, key), contains('82% · $range'));
          expect(shownUnder(tester, key), contains(unit));

          await toPage(d, theme, 1);
          expect(d.rect(key), isNotNull);
          await toPage(d, theme, 0);
          expect(d.rect(key), isNull);

          // Riding as well.
          await toPage(d, theme, 2);
          d.vehicle
            ..setSideStand(false)
            ..setSpeed(40);
          await d.settle();
          expect(d.rect(key), isNotNull);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('the rider\'s unit, the level colour, and a dash when unknown', (tester) async {
        final d = await Dash.boot(tester, profiles.first, theme: themeById(theme));
        d.vehicle
          ..setVehicleState(VehicleState.ready)
          ..setBattery(9);
        d.container.read(useMilesProvider.notifier).set(true);
        await d.settle();
        await toPage(d, theme, 2);
        final key = asideKey[theme]!;
        final p = d.container.read(uiThemeProvider);
        expect(colourOf(tester, key, '9%'), p.critical);
        expect(shownUnder(tester, key), contains(theme == 'classic' ? ' mi' : 'MI'));

        for (final (soc, colour) in [(10, p.warning), (20, p.warning), (21, p.bone)]) {
          d.vehicle.setBattery(soc);
          await d.settle();
          expect(colourOf(tester, key, '$soc%'), colour, reason: '$soc');
        }

        d.vehicle.state = d.vehicle.state.copyWith(socSeen: false, rangeSeen: false);
        await d.settle();
        expect(shownUnder(tester, key), contains('— · —'));
      });

      testWidgets('the trip still switches and resets beside it', (tester) async {
        final d = await Dash.boot(tester, profiles.last, theme: themeById(theme));
        d.vehicle.setVehicleState(VehicleState.ready);
        await d.settle();
        await toPage(d, theme, 2);
        final key = asideKey[theme]!;
        expect(d.rect(key), isNotNull);
        for (final id in ['trip-key', 'trip-reset']) {
          expect(d.rect(id)!.overlaps(d.rect(key)!), isFalse, reason: id);
          expect(find.byKey(ValueKey(id)).hitTestable(), findsOneWidget, reason: id);
        }
        await tester.tap(find.byKey(const ValueKey('trip-key')));
        await d.settle();
        expect(d.container.read(tripShowsRideProvider), isTrue);
        expect(d.rect(key), isNotNull);
      });
    });
  }

  testWidgets('Apex: pages shown again after a lock start on the battery page, and so does the aside', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: themeById('apex'));
    d.vehicle.setVehicleState(VehicleState.ready);
    await d.settle();
    await toPage(d, 'apex', 2);
    expect(d.rect('apex-battery-aside'), isNotNull);
    d.vehicle.setLocked(true);
    await d.settle();
    await tester.pump(const Duration(seconds: 2));
    d.vehicle.setLocked(false);
    await tester.pump(const Duration(seconds: 6));
    await d.settle();
    expect(d.rect('apex-battery'), isNotNull);
    expect(d.rect('apex-battery-aside'), isNull);
  });
}
