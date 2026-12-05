import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/helper_status.dart';
import 'package:opendash/screens/diagnostics/diagnostics_screen.dart';
import 'package:opendash/state/crash_recovery.dart';
import 'package:opendash/state/outside_apps.dart';
import 'package:opendash/state/passcode_gate.dart';

const _key = 'abababababababababababababababababababababababababababababababab';

/// Apps on a scooter that has an app the catalogue warns about, and one it
/// does not list.
void main() {
  late ProviderContainer container;
  late MockPlatformService platform;
  Finder k(String id) => find.byKey(ValueKey(id));

  final doc = jsonDecode(CatalogStore.bundledJson) as Map<String, Object?>;
  final json = jsonEncode({
    ...doc,
    'flagged': [
      {'id': 's1mods', 'name': 'S1 Mods', 'reason': 'Switches the scooter to service mode.', 'signers': [_key]},
    ],
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> openApps(WidgetTester tester) async {
    OutsideAppsNotifier.resetForTest();
    platform = MockPlatformService()
      ..addLaunchable(const InstalledApp(package: 'com.mod.hmi', label: 'Mod Home', signers: [_key]))
      ..addLaunchable(const InstalledApp(package: 'org.notes', label: 'Notes'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        platformServiceProvider.overrideWithValue(platform),
        catalogPublicKeyProvider.overrideWithValue(''),
        bundledCatalogProvider.overrideWithValue(json),
      ],
      child: const OpenDashApp(),
    ));
    await tester.pump();
    container = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    container.read(vehicleProvider.notifier).setLocked(false);
    await settle(tester);
    container.read(appLauncherOpenProvider.notifier).open();
    await settle(tester);
  }

  testWidgets('opens on the warning, with the reason and Remove; never a tile in the grid', (tester) async {
    await openApps(tester);
    expect(container.read(appsSectionProvider), AppSection.warned);
    expect(tester.widget<Text>(k('flagged-count')).data, 'One app OpenDash warns about is on this scooter');
    expect(k('flagged-app-com.mod.hmi'), findsOneWidget);
    expect(find.text('Switches the scooter to service mode.'), findsOneWidget);
    expect(find.textContaining('S1 Mods'), findsNothing, reason: 'the flagged list names no mod to riders');

    await tester.tap(k('flagged-remove-com.mod.hmi'));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(platform.uninstallRequests, ['com.mod.hmi']);
    expect(k('flagged-app-com.mod.hmi'), findsNothing);
    expect(find.text('Nothing here now.'), findsOneWidget);

    for (final s in [AppSection.ride, AppSection.parked, AppSection.advanced]) {
      container.read(appsSectionProvider.notifier).set(s);
      await settle(tester);
      expect(find.text('Mod Home'), findsNothing, reason: s.name);
      expect(find.text('Notes'), findsNothing, reason: s.name);
    }
  });

  testWidgets('other apps sit under one row of their own, and open from there', (tester) async {
    await openApps(tester);
    expect(k('apps-section-other'), findsOneWidget);
    await tester.tap(k('apps-section-other'));
    await settle(tester);
    expect(find.textContaining('Not checked by OpenDash'), findsOneWidget);
    expect(k('other-app-org.notes'), findsOneWidget);
    expect(k('other-app-com.mod.hmi'), findsNothing);
    await tester.tap(k('other-app-org.notes'));
    await settle(tester);
    expect(container.read(mockAppProvider)?.package, 'org.notes');
  });

  testWidgets('Open anyway: the passcode, then a full-screen warning that counts down', (tester) async {
    await openApps(tester);
    await tester.tap(k('flagged-open-com.mod.hmi'));
    await settle(tester);
    expect(container.read(passcodeGateProvider).open, isTrue);
    for (final d in [1, 2, 3, 4, 5, 6]) {
      container.read(passcodeGateProvider.notifier).enterDigit(d);
    }
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(k('flagged-open-screen'), findsOneWidget);
    expect(find.text('Mod Home can harm your scooter'), findsOneWidget);
    expect(find.textContaining('S1 Mods'), findsNothing);
    expect(find.textContaining('Open anyway in'), findsOneWidget);
    await tester.tap(k('flagged-open-anyway'));
    await settle(tester);
    expect(container.read(mockAppProvider), isNull);
    for (var i = 0; i < WarnedOpenNotifier.hold; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settle(tester);
    expect(find.descendant(of: k('flagged-open-anyway'), matching: find.text('Open anyway')), findsOneWidget);
    await tester.tap(k('flagged-open-cancel'));
    await settle(tester);
    expect(k('flagged-open-screen'), findsNothing);
    expect(container.read(mockAppProvider), isNull);
  });

  testWidgets('Diagnostics says service mode is on, and that another app switched the helper off', (tester) async {
    await openApps(tester);
    container.read(appLauncherOpenProvider.notifier).close();
    platform.scooterModeValue = 'serv';
    container.read(helperStatusProvider.notifier).report({'connected': true, 'a11y': false, 'installed': 13, 'bundled': 13});
    container.read(diagTabProvider.notifier).set(DiagTab.connections);
    container.read(diagnosticsOpenProvider.notifier).open();
    await settle(tester);
    await tester.scrollUntilVisible(k('diag-helper-off'), 200, scrollable: find.descendant(of: k('diag-connections'), matching: find.byType(Scrollable)).first);
    expect(find.text('Service mode is on'), findsOneWidget);
    expect(k('diag-scooter-mode-help'), findsOneWidget);
    expect(find.text('Another app switched OpenDash Helper off'), findsOneWidget);
    expect(k('diag-helper-on'), findsOneWidget);
  });
}
