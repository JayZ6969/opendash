// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// What a cross-check of Classic against Apex found (2026-11-30): the two
// themes told the rider different things, or one of them told it wrong.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/themes/apex/apex_theme.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

import '../conformance/support.dart';

final classic = themeRegistry.first;
const apex = ApexTheme();

Future<ProviderContainer> boot(WidgetTester tester, DashSkin theme, {bool unlock = true, List overrides = const []}) async {
  tester.view.physicalSize = const Size(1280, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: [chosenSkinProvider.overrideWithValue(theme), ...overrides], child: const OpenDashApp()));
  final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
  await tester.pump(const Duration(seconds: 3));
  if (unlock) {
    c.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump(const Duration(seconds: 6));
  }
  return c;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 400));
}

String text(String key) => (find.byKey(ValueKey(key)).evaluate().single.widget as Text).data!;

void stale(ProviderContainer c, bool on) {
  final n = c.read(vehicleProvider.notifier);
  n.state = n.state.copyWith(hhmisStale: on);
}

void main() {
  setUpAll(loadDashFonts);

  // A, and Classic's state word: a P, R or H from data that stopped
  // arriving looked live on Apex, and Classic said PARKED under a "—".
  group('stale data never looks live', () {
    for (final (name, setup) in [
      ('parked', (VehicleNotifier n) => n.setVehicleState(VehicleState.parked)),
      ('in reverse', (VehicleNotifier n) => n
        ..setVehicleState(VehicleState.ready)
        ..activateReverse()),
      ('held on a hill', (VehicleNotifier n) => n
        ..setVehicleState(VehicleState.ready)
        ..setHillHold(true)),
    ]) {
      testWidgets('Apex: a dash and NO DATA, $name', (tester) async {
        final c = await boot(tester, apex);
        setup(c.read(vehicleProvider.notifier));
        await settle(tester);
        stale(c, true);
        await settle(tester);
        expect(text('apex-hero'), '—');
        expect(find.textContaining('NO\nDATA'), findsOneWidget);
        stale(c, false);
        await settle(tester);
        expect(text('apex-hero'), isNot('—'));
      });

      testWidgets('Classic: NO DATA under the dash, $name', (tester) async {
        final c = await boot(tester, classic);
        setup(c.read(vehicleProvider.notifier));
        await settle(tester);
        stale(c, true);
        await settle(tester);
        expect(text('speed-numeral'), '—');
        expect(find.byKey(const ValueKey('wordmark-NO_DATA')), findsOneWidget);
        expect(find.text('NO DATA'), findsOneWidget);
        for (final w in ['PARKED', 'READY', 'REVERSE', 'HILL HOLD']) {
          expect(find.text(w), findsNothing, reason: w);
        }
      });
    }
  });
}
