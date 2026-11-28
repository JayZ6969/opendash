import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/settings_state.dart';

import '../../conformance/support.dart';

void main() {
  setUpAll(loadDashFonts);

  late ProviderContainer c;
  Finder k(String id) => find.byKey(ValueKey(id));

  Future<void> open(WidgetTester tester, {bool setUp = true}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
    await tester.pump();
    c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 3));
    c.read(vehicleProvider.notifier).setLocked(false);
    if (setUp) c.read(vehicleProvider.notifier).setCustomRideSetUp(true);
    await tester.pump(const Duration(seconds: 6));
    c.read(settingsScreenOpenProvider.notifier).open();
    await tester.pump();
    c.read(settingsSectionProvider.notifier).set(SettingsSection.riding);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('nothing of it shows on a scooter that never reports the mode', (tester) async {
    await open(tester, setUp: false);
    expect(k('custom-ride-card'), findsNothing);
  });

  testWidgets('the switch takes the mode off the handlebar, and the editor opens on the scooter\'s own values', (tester) async {
    await open(tester);
    expect(k('custom-ride-card'), findsOneWidget);
    expect(find.text('40 %'), findsOneWidget);
    expect(find.text('65 km/h'), findsOneWidget);
    expect(k('custom-ride-save'), findsNothing, reason: 'nothing to save until something is moved');

    await tester.tapAt(tester.getRect(k('custom-ride-enabled')).centerRight - const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.read(vehicleProvider).customRide.enabled, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lowering power brings the top speed down to its cap, and Save sends the pair', (tester) async {
    await open(tester);
    final n = c.read(vehicleProvider.notifier);
    await n.saveCustomRide(topSpeedKmh: 110, powerPercent: 90, throttle: 2, regen: 2);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('110 km/h'), findsOneWidget);

    // One step down on the power row's minus: 90 % to 80 %, whose cap is 100.
    final minus = find.descendant(of: k('custom-ride-power'), matching: find.byType(GestureDetector)).first;
    await tester.tap(minus);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('80 %'), findsOneWidget);
    expect(find.text('100 km/h'), findsOneWidget);
    expect(c.read(vehicleProvider).customRide.powerPercent, 90, reason: 'not sent before Save');

    await tester.ensureVisible(k('custom-ride-save'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.descendant(of: k('custom-ride-save'), matching: find.byType(GestureDetector)).first);
    await tester.pump(const Duration(milliseconds: 300));
    final saved = c.read(vehicleProvider).customRide;
    expect((saved.powerPercent, saved.topSpeedKmh, saved.throttle, saved.regen), (80, 100, 2, 2));
    expect(k('custom-ride-save'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cancel puts the scooter\'s values back', (tester) async {
    await open(tester);
    final low = find.descendant(of: k('custom-ride-throttle'), matching: find.text('Low'));
    await tester.ensureVisible(low);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(low);
    await tester.pump(const Duration(milliseconds: 300));
    expect(k('custom-ride-save'), findsOneWidget);
    await tester.ensureVisible(k('custom-ride-cancel'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(k('custom-ride-cancel'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(k('custom-ride-save'), findsNothing);
    expect(c.read(vehicleProvider).customRide.throttle, 2);
  });
}
