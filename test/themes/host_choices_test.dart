import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';
import 'package:opendash/widgets/indicators/telltale_strip.dart';
import 'package:opendash/widgets/status_bar/status_bar.dart';

/// Classic's cluster with every other host choice: the quick controls pulled
/// from the top, Apps by a key in the cluster, the tell-tales in the strip.
class _Elsewhere extends DashSkin {
  const _Elsewhere();
  @override
  String get id => 'elsewhere';
  @override
  String get name => 'Elsewhere';
  @override
  List<PaletteSpec> get palettes => classicTheme.palettes;
  @override
  List<ProtectedRegion> get protectedRegions => const [];
  @override
  HostChoices get host => const HostChoices(
        quickControls: QuickControlsPull.topPull,
        appsEntry: {AppsEntry.clusterKey},
        telltales: TelltaleAnchor.inStatus,
      );
  @override
  Widget buildCluster(ClusterKit kit) => Stack(children: [
        Positioned.fill(child: classicTheme.buildCluster(kit)),
        Positioned(left: 210, top: 520, child: kit.appsKey()),
      ]);
}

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
    ..setMediaPlaying(true);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  return c;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  group('validation', () {
    test("Classic's choices are valid", () => expect(const HostChoices().validate(), isEmpty));
    test('no way into Apps is refused', () {
      expect(const HostChoices(appsEntry: {}).validate(), ['no way into Apps']);
    });
    test('a top pull over the tell-tales under the strip is refused', () {
      expect(const HostChoices(quickControls: QuickControlsPull.topPull).validate(), hasLength(1));
      expect(const HostChoices(quickControls: QuickControlsPull.topPull, telltales: TelltaleAnchor.inStatus).validate(), isEmpty);
    });
    test('what moved between two themes is exactly what differs', () {
      expect(const _Elsewhere().host.changesFrom(const HostChoices()), [HostChange.quickControls, HostChange.appsEntry]);
      expect(const HostChoices().changesFrom(const HostChoices()), isEmpty);
    });
  });

  // Every host feature has a way in, on Classic and with every other choice.
  for (final theme in [classicTheme, const _Elsewhere()]) {
    group('${theme.id}: every feature has a way in', () {
      testWidgets('quick controls open and close', (tester) async {
        final c = await boot(tester, theme);
        if (theme.host.quickControls == QuickControlsPull.rightEdge) {
          await tester.tap(find.byKey(const ValueKey('ctl-handle')));
        } else {
          await tester.flingFrom(const Offset(640, 20), const Offset(0, 120), 1000);
        }
        await settle(tester);
        expect(c.read(controlPanelOpenProvider), isTrue);
        expect(find.byKey(const ValueKey('ctl-hazard')), findsOneWidget);
        await tester.tapAt(const Offset(640, 600));
        await settle(tester);
        expect(c.read(controlPanelOpenProvider), isFalse);
      });

      testWidgets('Apps opens', (tester) async {
        final c = await boot(tester, theme);
        if (theme.host.appsEntry.contains(AppsEntry.swipeUp)) {
          expect(find.byKey(const ValueKey('apps-key')), findsNothing);
          await tester.flingFrom(const Offset(640, 760), const Offset(0, -200), 1500);
        } else {
          expect(find.byKey(const ValueKey('apps-swipe-zone')), findsNothing);
          await tester.tap(find.byKey(const ValueKey('apps-key')));
        }
        await settle(tester);
        expect(c.read(appLauncherOpenProvider), isTrue);
      });

      testWidgets('Settings, the widget pages, the trunk and media are there', (tester) async {
        final c = await boot(tester, theme);
        await tester.tap(find.byKey(const ValueKey('dot-1')));
        await settle(tester);
        expect(c.read(widgetPageProvider), 1);
        expect(find.byKey(const ValueKey('dash-trunk')), findsOneWidget);
        expect(find.byKey(const ValueKey('np-play')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('status-settings')));
        await settle(tester);
        expect(c.read(settingsScreenOpenProvider), isTrue);
      });

      testWidgets('the tell-tales are where the theme said', (tester) async {
        await boot(tester, theme);
        final inStrip = find.descendant(of: find.byType(StatusBar), matching: find.byType(TelltaleStrip));
        if (theme.host.telltales == TelltaleAnchor.inStatus) {
          expect(inStrip, findsOneWidget);
          expect(find.byKey(const ValueKey('status-clock')), findsNothing);
        } else {
          expect(inStrip, findsNothing);
          expect(find.byKey(const ValueKey('telltale-strip-position')), findsOneWidget);
        }
      });
    });
  }

  test('every registered theme leaves a way into Apps and passes validation', () {
    for (final t in themeRegistry) {
      expect(t.host.appsEntry, isNotEmpty, reason: t.id);
      expect(t.host.validate(), isEmpty, reason: t.id);
    }
  });
}
