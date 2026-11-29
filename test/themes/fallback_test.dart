import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/toast_state.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/widgets/gauges/speed_dial.dart';

/// Throws from its cluster's own build: at once, or a level down.
class _Broken extends DashSkin {
  const _Broken({required this.deep});
  final bool deep;

  @override
  String get id => 'broken';
  @override
  String get name => 'Broken';
  @override
  List<PaletteSpec> get palettes => const [PaletteSpec('dark', DashTheme.dark)];
  @override
  List<ProtectedRegion> get protectedRegions => const [];

  @override
  Widget buildCluster(ClusterKit kit) {
    if (!deep) throw StateError('broken at once');
    return const _Boom();
  }
}

class _Boom extends StatelessWidget {
  const _Boom();
  @override
  Widget build(BuildContext context) => throw StateError('broken a level down');
}

void main() {
  setUp(() {
    AnalyticsLogger.instance.resetForTest();
    ThemeFailure.sourceOf = (_) => 'fallback_test.dart';
  });
  tearDown(() => ThemeFailure.sourceOf = (t) => '/themes/${t.id}/');

  for (final deep in [false, true]) {
    testWidgets('a theme that throws ${deep ? 'while its parts build' : 'from buildCluster'} hands over to Classic', (tester) async {
      tester.view.physicalSize = const Size(1280, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final previous = FlutterError.onError;
      late ProviderContainer c;
      FlutterError.onError = (d) {
        if (!claimThemeFailure(c, d.exception, d.stack)) previous!(d);
      };
      await tester.pumpWidget(ProviderScope(
        overrides: [chosenSkinProvider.overrideWithValue(_Broken(deep: deep))],
        child: const OpenDashApp(),
      ));
      c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
      await tester.pump(const Duration(seconds: 3));
      c.read(vehicleProvider.notifier).setLocked(false);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      FlutterError.onError = previous;

      expect(c.read(themeFailureProvider), 'broken');
      expect(c.read(activeSkinProvider).id, 'classic');
      // Classic's dial is on screen: the rider has a speedometer.
      expect(find.byType(SpeedDial), findsOneWidget);
      expect(AnalyticsLogger.instance.recent('theme', 'failed').single['data'], {'theme': 'broken', 'error': 'StateError'});
      expect(c.read(toastProvider)?.message, contains('showing Classic'));
    });
  }
}
