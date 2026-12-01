import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_commands.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/alert_state.dart';
import 'package:opendash/themes/engine/core_kit.dart';
import 'package:opendash/themes/registry.dart';

/// 2026-12-01 rider feedback: the low-battery Got it was missed among
/// banners that only inform, and two banners came back on every hard pull
/// or every ride below 20 %, drawing eyes off the road.
void main() {
  late ProviderContainer c;
  VehicleNotifier v() => c.read(vehicleProvider.notifier);

  Future<void> boot(WidgetTester tester, {String theme = 'classic'}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [chosenSkinProvider.overrideWithValue(themeById(theme))],
      child: const OpenDashApp(),
    ));
    c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 3));
    v().setLocked(false);
    await tester.pump(const Duration(seconds: 6));
    v().setVehicleState(VehicleState.ready);
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final theme in themeRegistry.map((t) => t.id)) {
    group(theme, () {
      testWidgets('the low-battery Got it is a card at a stop, not a banner, and closes with Got it', (tester) async {
        await boot(tester, theme: theme);
        v().setNotice(vehicleCommands[188]!.notice(188));
        await settle(tester);
        expect(find.byKey(const ValueKey('low-battery-card')), findsOneWidget);
        expect(find.byKey(const ValueKey('alert-banner')), findsNothing);
        final card = tester.getRect(find.byKey(const ValueKey('low-battery-ack')));
        expect(card.height, greaterThanOrEqualTo(88));
        await tester.tap(find.byKey(const ValueKey('low-battery-ack')));
        await settle(tester);
        expect(c.read(vehicleProvider).notice, isNull);
        expect(find.byKey(const ValueKey('low-battery-card')), findsNothing);
      });

      testWidgets('on the move it stays the banner, out of the middle of the dash', (tester) async {
        await boot(tester, theme: theme);
        v()
          ..setSideStand(false)
          ..setSpeed(30);
        await settle(tester);
        v().setNotice(vehicleCommands[189]!.notice(189));
        await settle(tester);
        expect(find.byKey(const ValueKey('low-battery-card')), findsNothing);
        expect(c.read(visibleAlertsProvider).map((a) => a.action), contains(AlertAction.ackLowBattery));
      });

      testWidgets('a derate is a word in the status strip, not a banner', (tester) async {
        await boot(tester, theme: theme);
        v().setDerating(true);
        await settle(tester);
        expect(c.read(visibleAlertsProvider), isEmpty);
        expect(find.byKey(const ValueKey('status-derated')), findsOneWidget);
      });
    });
  }

  testWidgets('the battery at its limit is said on the power readout, never in a banner', (tester) async {
    await boot(tester);
    v()
      ..setSideStand(false)
      ..setSpeed(40);
    c.read(vehicleProvider.notifier).state = c.read(vehicleProvider).copyWith(
          power: 5.0,
          dischargePowerLimitW: 7600,
          peaks: const ScooterPeaks(dischargeLimitW: 12300),
        );
    await settle(tester);
    expect(c.read(vehicleProvider).batteryAtLimit, isTrue);
    expect(c.read(powerViewProvider).limited, isTrue);
    expect(c.read(visibleAlertsProvider), isEmpty);
    expect(find.byKey(const ValueKey('limit-caption')), findsOneWidget);
  });

  testWidgets('Apex says LIMIT where PWR goes', (tester) async {
    await boot(tester, theme: 'apex');
    v()
      ..setSideStand(false)
      ..setSpeed(40);
    c.read(vehicleProvider.notifier).state = c.read(vehicleProvider).copyWith(
          power: 5.0,
          dischargePowerLimitW: 7600,
          peaks: const ScooterPeaks(dischargeLimitW: 12300),
        );
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('apex-power-label'))).data, 'LIMIT');
  });
}
