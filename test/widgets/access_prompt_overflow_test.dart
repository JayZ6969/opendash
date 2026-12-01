import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/state/access_state.dart';
import 'package:opendash/widgets/overlays/access_prompt_overlay.dart';

void main() {
  // Seen on the 1280x768 emulator: with the island's Back the prompt lists
  // six accesses, and after a Continue the command service could not carry
  // out, each has its own link to Android's page. That was 47 px taller than
  // the screen.
  testWidgets('every access off and every grant refused still fits on the screen', (tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = MockPlatformService()
      ..overlayAllowed = false
      ..installAllowed = false
      ..notificationAccess = false
      ..usageAccess = false
      ..defaultHome = false
      ..islandBackOn = false
      ..writeSettings = false
      ..grantsRefused = true;
    final c = ProviderContainer(overrides: [platformServiceProvider.overrideWithValue(platform)]);
    addTearDown(c.dispose);
    c.read(vehicleProvider.notifier)
      ..setConnected(true)
      ..setVehicleState(VehicleState.parked)
      ..setLocked(false);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: Stack(children: [SizedBox(width: 1280, height: 768), AccessPromptOverlay()])),
    ));
    await c.read(accessProvider.notifier).review();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('access-allow')));
    await tester.pump();
    await tester.pump();
    // A build carries the helper or the island's own Back, never both.
    expect(c.read(accessProvider).failed, hasLength(Access.values.length - 1));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('access-done')).hitTestable(), findsOneWidget, reason: 'the buttons stay on screen');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('access-open-back')), 100);
    expect(find.byKey(const ValueKey('access-open-back')).hitTestable(), findsOneWidget);
  });
}
