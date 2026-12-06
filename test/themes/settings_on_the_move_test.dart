import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/shortcut_key.dart';
import 'package:opendash/state/active_theme.dart';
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
/// the cluster's SETTINGS key, the quick controls' key,
/// a long press on brightness (Settings → Display) and on Wi-Fi
/// (Settings → Connectivity).
const taps = ['status-settings', 'settings-key', 'ctl-settings'];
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

  // 2026-12-06 audit R6: one rule on every theme. Apps, Settings and the
  // trunk are not there on the move (Classic's strip never showed them);
  // the way back to an app for the ride is.
  group("the kit's keys that wait for a stop are not there on the move", () {
    for (final theme in themeRegistry) {
      testWidgets('${theme.id}: no Apps, Settings or trunk key riding, all back at a stop', (tester) async {
        final c = await boot(tester, theme);
        for (final key in ['apps-key', 'settings-key', 'dash-trunk', 'status-apps', 'status-settings']) {
          expect(k(key), findsNothing, reason: key);
        }
        c.read(vehicleProvider.notifier).setSpeed(0);
        await tester.pump(const Duration(seconds: 3));
        await settle(tester);
        final shown = [for (final key in ['apps-key', 'settings-key', 'dash-trunk', 'status-apps', 'status-settings']) if (k(key).hitTestable().evaluate().isNotEmpty) key];
        expect(shown.where((s) => s.contains('apps')), isNotEmpty, reason: '$shown');
        expect(shown.where((s) => s.contains('settings')), isNotEmpty, reason: '$shown');
      });
    }

    testWidgets('Apex: SETTINGS opens at a stop', (tester) async {
      final c = await boot(tester, themeById('apex'));
      c.read(vehicleProvider.notifier).setSpeed(0);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(keyStrength(tester, k('settings-key')), 1);
      await tester.tap(k('settings-key'));
      await settle(tester);
      expect(c.read(settingsScreenOpenProvider), isTrue);
      expect(c.read(toastProvider), isNull);
    });

    testWidgets('the shortcut, GET MAPS, still stands back on the move', (tester) async {
      final c = await boot(tester, themeById('apex'));
      c.read(shortcutChoiceProvider.notifier).choose('maps');
      await tester.pump(const Duration(milliseconds: 600));
      expect(keyStrength(tester, k('shortcut-key')), lessThan(1));
    });
  });
}
