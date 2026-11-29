import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/toast_state.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

import '../conformance/support.dart';

Future<ProviderContainer> boot(WidgetTester tester, DashSkin theme) async {
  tester.view.physicalSize = const Size(1280, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: [chosenSkinProvider.overrideWithValue(theme)], child: const OpenDashApp()));
  final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
  await tester.pump(const Duration(seconds: 3));
  c.read(vehicleProvider.notifier).setLocked(false);
  await tester.pump(const Duration(seconds: 6));
  c.read(vehicleProvider.notifier)
    ..setVehicleState(VehicleState.ready)
    ..setSideStand(false)
    ..setSpeed(35);
  await settle(tester);
  return c;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Finder k(String key) => find.byKey(ValueKey(key));

/// Every way into Settings a theme's dashboard has: the status strip's gear,
/// the cluster's SETTINGS key, the quick controls' key and the shade's card,
/// a long press on brightness (Settings → Display) and on Wi-Fi
/// (Settings → Connectivity).
const taps = ['status-settings', 'settings-key', 'ctl-settings', 'shade-settings'];
const longPresses = ['ctl-brightness', 'status-wifi'];

void main() {
  setUpAll(loadDashFonts);
  setUp(AnalyticsLogger.instance.resetForTest);

  for (final theme in themeRegistry) {
    testWidgets('${theme.id}: Settings does not open on the move from any entry', (tester) async {
      final c = await boot(tester, theme);
      Future<void> tryAll() async {
        for (final key in taps) {
          if (k(key).hitTestable().evaluate().isEmpty) continue;
          await tester.tap(k(key));
          await settle(tester);
        }
        for (final key in longPresses) {
          if (k(key).hitTestable().evaluate().isEmpty) continue;
          await tester.longPress(k(key));
          await settle(tester);
        }
        expect(c.read(settingsScreenOpenProvider), isFalse);
      }

      await tryAll();
      // With the quick controls open, whichever way the theme pulls them.
      c.read(controlPanelOpenProvider.notifier).open();
      await settle(tester);
      await tryAll();
      c.read(settingsScreenOpenProvider.notifier).open();
      await settle(tester);
      expect(c.read(settingsScreenOpenProvider), isFalse);
    });
  }

  group("the kit's keys that wait for a stop look it on the move and say why", () {
    final apex = themeById('apex');

    double opacity(WidgetTester tester, String key) =>
        tester.widget<AnimatedOpacity>(find.descendant(of: k(key), matching: find.byType(AnimatedOpacity)).first).opacity;

    testWidgets('SETTINGS dims and does nothing on the move: no toast to read', (tester) async {
      final c = await boot(tester, apex);
      expect(opacity(tester, 'settings-key'), lessThan(1));
      expect(opacity(tester, 'dash-trunk'), lessThan(1));
      await tester.tap(k('settings-key'));
      await settle(tester);
      expect(c.read(settingsScreenOpenProvider), isFalse);
      expect(c.read(toastProvider), isNull);
      expect(AnalyticsLogger.instance.recent('ui', 'tap').last['data'], containsPair('allowed', false));
      c.read(vehicleProvider.notifier).setSpeed(0);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(opacity(tester, 'settings-key'), 1);
      await tester.tap(k('settings-key'));
      await settle(tester);
      expect(c.read(settingsScreenOpenProvider), isTrue);
    });

    testWidgets('APPS, unless it is the way back to an app for the ride', (tester) async {
      final c = await boot(tester, apex);
      expect(opacity(tester, 'apps-key'), lessThan(1));
      await tester.tap(k('apps-key'));
      await settle(tester);
      expect(c.read(appLauncherOpenProvider), isFalse);
      expect(c.read(toastProvider)?.message, 'Apps open when the scooter is stopped');
    });

    testWidgets('the shortcut, GET MAPS', (tester) async {
      await boot(tester, apex);
      expect(opacity(tester, 'shortcut-key'), lessThan(1));
    });
  });
}
