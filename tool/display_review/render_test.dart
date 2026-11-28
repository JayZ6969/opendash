import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/widgets/gauges/battery_ring.dart';
import 'package:opendash/state/riding_lockout.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/access_state.dart';
import 'package:opendash/state/crash_recovery.dart';
import 'package:opendash/state/media_state.dart';
import 'package:opendash/screens/diagnostics/diagnostics_screen.dart';
import 'package:opendash/state/screen_state.dart';
import 'package:opendash/state/bt_settings.dart';
import 'package:opendash/state/passcode_state.dart';
import 'package:opendash/screens/settings/settings_screen.dart';

/// Render the real app at the two most common display profiles in the
/// anonymous install export. Run with:
/// `flutter test tool/display_review/render_test.dart --dart-define=OPENDASH_NO_DEV_PANEL=true`
/// PNGs go to build/display-review at native pixel dimensions.
void main() {
  // This harness lives under tool/, outside test/flutter_test_config.dart.
  // Keep first-run onboarding from covering the screens being inspected.
  AccessNotifier.debugAskAfterUnlock = false;
  testWidgets('capture scooter display profiles and effective touch sizes', (
    tester,
  ) async {
    await _loadFonts();
    for (final profile in const [
      _Profile('1280x768', Size(1280, 768), 236),
      _Profile('800x480', Size(800, 480), 165),
    ]) {
      tester.view.physicalSize = profile.pixels;
      tester.view.devicePixelRatio = profile.dpi / 160;
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: const ProviderScope(child: OpenDashApp()),
        ),
      );
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OpenDashApp)),
      );
      final vehicle = container.read(vehicleProvider.notifier);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
      vehicle.setLocked(false);
      vehicle.setVehicleState(VehicleState.ready);
      vehicle.setSpeed(38);
      vehicle.setNavActive(false);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      _reportTouchGeometry(tester, profile);
      await _capture(
        tester,
        boundaryKey,
        '${profile.name}-dashboard.png',
        profile.dpi / 160,
      );

      // Parked/ready reveals controls which correctly hide while moving.
      vehicle.setSpeed(0);
      await tester.pump(const Duration(seconds: 1));
      _reportTouchGeometry(tester, profile);
      if (profile.name == '800x480') {
        for (final id in [
          'status-apps',
          'status-settings',
          'status-wifi',
          'status-bt',
          'status-bell',
          'status-clock',
          'trip-reset',
          'mode-row-normal',
        ]) {
          final rect = tester.getRect(find.byKey(ValueKey(id)));
          expect(
            rect.width,
            greaterThanOrEqualTo(48),
            reason: '$id width in dp',
          );
          expect(
            rect.height,
            greaterThanOrEqualTo(48),
            reason: '$id height in dp',
          );
        }
        final clockRect = tester.getRect(
          find.byKey(const ValueKey('status-clock')),
        );
        for (final id in ['status-apps', 'status-settings']) {
          expect(
            clockRect.overlaps(tester.getRect(find.byKey(ValueKey(id)))),
            isFalse,
            reason: '$id must not collide with the centered clock at ${profile.name}',
          );
        }
        expect(container.read(ridingLockoutProvider), isFalse);

        // Verify the popup's actual drag lane and render it at the compact
        // profile; its 64 px predecessor was below the shared touch floor.
        container.read(volumeOverlayProvider.notifier).open();
        await tester.pump(const Duration(milliseconds: 300));
        final volumeTarget = tester.getRect(
          find.byKey(const ValueKey('volume-slider-target')),
        );
        expect(volumeTarget.height, greaterThanOrEqualTo(48));
        final beforeVolume = container.read(vehicleProvider).volume;
        await tester.timedDragFrom(
          volumeTarget.topLeft + Offset(4, volumeTarget.height / 2),
          Offset(volumeTarget.width * 0.55, 0),
          const Duration(milliseconds: 350),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(container.read(vehicleProvider).volume, greaterThan(beforeVolume));
        await _capture(
          tester,
          boundaryKey,
          '${profile.name}-volume.png',
          profile.dpi / 160,
        );
        container.read(volumeOverlayProvider.notifier).dismiss();
        await tester.pump(const Duration(milliseconds: 300));

        // Exercise real tap actions on the scaled surface, then verify that
        // the long settings list still scrolls after the larger touch floor.
        await tester.tap(find.byKey(const ValueKey('mode-row-sport')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(vehicleProvider).driveMode, DriveMode.sport);

        vehicle.setCustomRideSetUp(true);
        await tester.pump(const Duration(milliseconds: 500));
        final customMode = tester.getRect(
          find.byKey(const ValueKey('mode-row-custom')),
        );
        final customLadder = tester.getRect(
          find.byKey(const ValueKey('mode-ladder')),
        );
        final trunk = tester.getRect(find.byKey(const ValueKey('dash-trunk')));
        expect(customMode.height, greaterThanOrEqualTo(48));
        expect(customLadder.bottom, lessThanOrEqualTo(trunk.top));
        vehicle.setCustomRideSetUp(false);
        await tester.pump(const Duration(milliseconds: 500));

        await tester.tap(find.byKey(const ValueKey('ctl-handle')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(controlPanelOpenProvider), isTrue);
        final brightnessTarget = tester.getRect(
          find.byKey(const ValueKey('ctl-brightness')),
        );
        expect(
          brightnessTarget.height,
          greaterThanOrEqualTo(64),
        );
        await tester.tap(find.byKey(const ValueKey('ctl-brightness')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(container.read(controlPanelOpenProvider), isTrue);
        container.read(controlPanelOpenProvider.notifier).close();
        await tester.pump(const Duration(milliseconds: 400));
        final controlEdge = tester.getRect(
          find.byKey(const ValueKey('ctl-edge')),
        );
        await tester.flingFrom(controlEdge.center, const Offset(-120, 0), 700);
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(controlPanelOpenProvider), isTrue);
        await _capture(
          tester,
          boundaryKey,
          '${profile.name}-control-panel.png',
          profile.dpi / 160,
        );
        await tester.fling(
          find.byKey(const ValueKey('ctl-surface')),
          const Offset(120, 0),
          700,
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(controlPanelOpenProvider), isFalse);

        // Page navigation remains available through the enlarged dot hit
        // cells as both a tap and a horizontal drag.
        expect(container.read(vehicleProvider).navActive, isFalse);
        await tester.fling(find.byType(PageView), const Offset(-90, 0), 700);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Torque'), findsOneWidget);
        final dot = find.byKey(const ValueKey('dot-2'));
        final dotRect = tester.getRect(dot);
        expect(dotRect.width, greaterThanOrEqualTo(48));
        await tester.tapAt(dotRect.topLeft + const Offset(2, 2));
        await tester.pump(const Duration(milliseconds: 300));
        expect(container.read(widgetPageProvider), 2);
        expect(container.read(vehicleProvider).navActive, isFalse);
        await tester.flingFrom(
          dotRect.topLeft + const Offset(2, 2),
          const Offset(90, 0),
          700,
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(container.read(widgetPageProvider), 1);
        // A slower, deliberate drag should work too; this catches the small
        // dot row stealing a drag from the underlying page view.
        await tester.timedDragFrom(
          dotRect.topLeft + const Offset(2, 2),
          const Offset(-50, 0),
          const Duration(milliseconds: 350),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(widgetPageProvider), 2);
        await tester.tap(find.byKey(const ValueKey('dot-0')));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(container.read(widgetPageProvider), 0);
        expect(find.byType(BatteryRing), findsOneWidget);
        await _capture(
          tester,
          boundaryKey,
          '${profile.name}-battery.png',
          profile.dpi / 160,
        );

        await tester.tap(find.byKey(const ValueKey('status-settings')));
        expect(container.read(settingsScreenOpenProvider), isTrue);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(container.read(settingsScreenOpenProvider), isTrue);
        expect(find.byType(SettingsScreen), findsOneWidget);
        final sidebar = tester.getRect(
          find.byKey(const ValueKey('section-riding')),
        );
        expect(sidebar.height, greaterThanOrEqualTo(48));
        final appsSwipe = tester.getRect(
          find.byKey(const ValueKey('apps-swipe-zone')),
        );
        expect(appsSwipe.height, greaterThanOrEqualTo(48));
        final bodyScroll = find
            .descendant(
              of: find.byKey(const ValueKey('settings-body')),
              matching: find.byType(Scrollable),
            )
            .last;
        await tester.tap(find.byKey(const ValueKey('section-riding')));
        await tester.pump(const Duration(milliseconds: 500));
        final scrollState = tester.state<ScrollableState>(bodyScroll);
        final before = scrollState.position.pixels;
        await tester.fling(bodyScroll, const Offset(0, -140), 700);
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          scrollState.position.pixels,
          greaterThan(before),
          reason: 'settings body scrolls vertically',
        );
        expect(tester.takeException(), isNull);
        await _capture(
          tester,
          boundaryKey,
          '${profile.name}-settings.png',
          profile.dpi / 160,
        );

        container.read(settingsScreenOpenProvider.notifier).close();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.fling(
          find.byKey(const ValueKey('apps-swipe-zone')),
          const Offset(0, -120),
          800,
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          container.read(appLauncherOpenProvider),
          isTrue,
          reason: 'bottom swipe opens Apps at 800×480',
        );
      }

      // Capture the rest of the rider-facing surfaces at native profile
      // dimensions, not just the home screen. These states share the same
      // fitted canvas but have different scroll and interaction patterns.
      container.read(appLauncherOpenProvider.notifier).close();
      await _settleOverlay(tester);
      container.read(appLauncherOpenProvider.notifier).open();
      await _settleOverlay(tester);
      expect(find.byKey(const ValueKey('apps-body')), findsOneWidget);
      _reportTargets(tester, profile, const ['app-android-auto']);
      await _capture(tester, boundaryKey, '${profile.name}-apps.png', profile.dpi / 160);
      container.read(appLauncherOpenProvider.notifier).close();
      await _settleOverlay(tester);

      container.read(diagnosticsOpenProvider.notifier).open();
      await _settleOverlay(tester);
      expect(find.byKey(const ValueKey('diag-body')), findsOneWidget);
      _reportTargets(tester, profile, const ['diag-tab-battery', 'diag-tab-liveData', 'diag-tab-faultCodes', 'diag-tab-connections']);
      await _capture(tester, boundaryKey, '${profile.name}-diagnostics.png', profile.dpi / 160);
      await tester.tap(find.byKey(const ValueKey('diag-tab-liveData')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(container.read(diagTabProvider), DiagTab.liveData);

      container.read(diagnosticsOpenProvider.notifier).close();
      await _settleOverlay(tester);
      container.read(btScreenOpenProvider.notifier).open();
      await _settleOverlay(tester);
      expect(find.byKey(const ValueKey('bt-body')), findsOneWidget);
      _reportTargets(tester, profile, const ['bt-power', 'bt-calls']);
      await _capture(tester, boundaryKey, '${profile.name}-bluetooth.png', profile.dpi / 160);
      final btPowerRect = tester.getRect(find.byKey(const ValueKey('bt-power')));
      await tester.tapAt(Offset(btPowerRect.right - 36, btPowerRect.center.dy));
      await tester.pump(const Duration(milliseconds: 300));
      expect(container.read(btSettingsProvider).on, isFalse, reason: 'Bluetooth switch toggles from its visible hit area');

      container.read(btScreenOpenProvider.notifier).close();
      await _settleOverlay(tester);
      vehicle.setCharging(true);
      await _settleOverlay(tester);
      expect(container.read(screenStateProvider), ScreenState.charging);
      _reportTargets(tester, profile, const ['charge-history-toggle']);
      await _capture(tester, boundaryKey, '${profile.name}-charging.png', profile.dpi / 160);
      await tester.tap(find.byKey(const ValueKey('charge-history-toggle')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('charge-history-row-0')), findsOneWidget);

      vehicle.setCharging(false);
      vehicle.setLocked(true);
      await _settleOverlay(tester);
      expect(container.read(screenStateProvider), ScreenState.locked);
      _reportTargets(tester, profile, const ['lock-brightness']);
      await _capture(tester, boundaryKey, '${profile.name}-locked.png', profile.dpi / 160);
      await tester.tap(find.text('1').last);
      await tester.pump();
      expect(container.read(passcodeProvider).enteredDigits, [1], reason: 'keypad takes a physical-profile tap');

      vehicle.setLocked(false);
      await _settleOverlay(tester);

      await tester.pumpWidget(const SizedBox.shrink());
    }
    addTearDown(tester.view.reset);
    addTearDown(() => AccessNotifier.debugAskAfterUnlock = true);
  });
}

Future<void> _settleOverlay(WidgetTester tester) async {
  // First frame rebuilds for the provider change; the next advances the
  // 250 ms slide/fade after AnimatedPositioned has created its controller.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _reportTargets(WidgetTester tester, _Profile profile, List<String> ids) {
  final ratio = profile.dpi / 160;
  for (final id in ids) {
    final finder = find.byKey(ValueKey(id));
    expect(finder, findsWidgets, reason: '$id is present for ${profile.name}');
    final rect = tester.getRect(finder.first);
    final dpWidth = rect.width;
    final dpHeight = rect.height;
    expect(dpWidth, greaterThanOrEqualTo(48), reason: '$id minimum width at ${profile.name}');
    expect(dpHeight, greaterThanOrEqualTo(48), reason: '$id minimum height at ${profile.name}');
    // ignore: avoid_print
    print('  $id ${dpWidth.toStringAsFixed(1)}×${dpHeight.toStringAsFixed(1)}dp '
        '(${(dpWidth * ratio).toStringAsFixed(1)}×${(dpHeight * ratio).toStringAsFixed(1)}px)');
  }
}

void _reportTouchGeometry(WidgetTester tester, _Profile profile) {
  const ids = [
    'status-apps',
    'status-settings',
    'status-wifi',
    'status-bt',
    'status-bell',
    'status-clock',
    'trip-reset',
    'ctl-handle',
    'mode-row-normal',
    'dot-0',
    'dot-1',
    'dot-2',
  ];
  final ratio = profile.dpi / 160;
  // ignore: avoid_print
  print('DISPLAY ${profile.name} @ ${profile.dpi}dpi');
  for (final id in ids) {
    final finder = find.byKey(ValueKey(id));
    if (finder.evaluate().isEmpty) continue;
    final rect = tester.getRect(finder.first);
    // `getRect` is in logical screen coordinates. Include both physical
    // pixels and dp to expose the actual hit target after FittedBox scaling.
    // ignore: avoid_print
    print(
      '  $id ${rect.width.toStringAsFixed(1)}x${rect.height.toStringAsFixed(1)}dp '
      '(${(rect.width * ratio).toStringAsFixed(1)}x${(rect.height * ratio).toStringAsFixed(1)}px)',
    );
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String name,
  double pixelRatio,
) async {
  // Let AnimatedSwitcher/Positioned repaint its final state before reading
  // the layer. Otherwise a just-opened screen can still show its predecessor.
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('build/display-review/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _loadFonts() async {
  Future<void> load(String family, String path) async {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    await loader.load();
  }

  await load('Archivo', 'assets/fonts/Archivo-Variable.ttf');
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = root == null
      ? null
      : File(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
  if (icons != null && icons.existsSync()) {
    await load('MaterialIcons', icons.path);
  }
}

class _Profile {
  const _Profile(this.name, this.pixels, this.dpi);
  final String name;
  final Size pixels;
  final int dpi;
}
