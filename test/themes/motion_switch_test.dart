import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/themes/engine/art/motion_art.dart';
import 'package:opendash/themes/motion/motion_theme.dart';
import 'package:opendash/themes/registry.dart';

import '../conformance/support.dart';

// 2026-12-07 (FAIL-3): kept Pulse, then tried Blades: Pulse's dotted dial
// stayed until a restart, and the trial showed the wrong art. Each Motion
// theme shares the cluster's widgets, so the art has to be made anew.
void main() {
  setUpAll(loadDashFonts);
  setUp(AnalyticsLogger.instance.resetForTest);

  testWidgets('switching live between the Motion themes draws the new theme\'s art at once', (tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
    final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 3));
    c.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump(const Duration(seconds: 6));
    c.read(vehicleProvider.notifier).setVehicleState(VehicleState.ready);

    final motion = themeRegistry.whereType<MotionTheme>().toList();
    expect(motion.length, greaterThan(1));
    String? artOnScreen() => (tester.state(find.byType(ArtLayer)) as dynamic).art.runtimeType.toString();
    for (final t in [...motion, motion.first]) {
      c.read(storedThemeIdProvider.notifier).set(t.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(c.read(activeSkinProvider).id, t.id);
      expect(artOnScreen(), createArt(t.art).runtimeType.toString(), reason: t.id);
    }
  });
}
