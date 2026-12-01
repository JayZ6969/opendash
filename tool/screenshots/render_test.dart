// Renders the README's screenshots at the scooter's 1280x768 panel, with the
// app's demo data, each by name, so they can be made again. Lives outside
// test/, so `flutter test` does not run it. Run:
//   flutter test tool/screenshots/render_test.dart --dart-define=OPENDASH_NO_DEV_PANEL=true
// PNGs land in build/screenshots: copy them to screenshots/, and
// build/screenshots/themes/* to screenshots/themes/.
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
import 'package:opendash/services/trusted_clock.dart';
import 'package:opendash/state/access_state.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/auto_brightness.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/crash_recovery.dart';
import 'package:opendash/state/riding_settings.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

const out = 'build/screenshots';
const size = Size(1280, 768);
const dpr = 236.0 / 160;

// ignore_for_file: invalid_use_of_visible_for_testing_member
void main() {
  AccessNotifier.debugAskAfterUnlock = false;
  AutoThemeScheduler.clock = () => DateTime(2026, 1, 1, 12);
  TrustedClock.wall = () => DateTime(2026, 1, 1, 10, 24);
  AutoBrightness.clock = () => DateTime(2026, 1, 1, 12);
  RidingFeature.debugDefaults = const {RidingFeature.autoBrightness: false};

  testWidgets('README screenshots', timeout: Timeout.none, (t) async {
    final s = await _start(t, classicTheme);
    final v = s.v;
    final c = s.c;
    c.read(themeProvider.notifier).setTheme(DashTheme.dark);
    await _ride(t, v, DriveMode.hyper, 66, 6.0);
    await s.shot('riding');
    c.read(themeProvider.notifier).setTheme(DashTheme.light);
    await _ride(t, v, DriveMode.normal, 42, 2.4);
    await s.shot('light-theme');
    c.read(themeProvider.notifier).setTheme(DashTheme.dark);
    v.setCruise(CruiseMode.active);
    await _ride(t, v, DriveMode.normal, 48, 3.1);
    await s.shot('cruise');
    v.setCruise(CruiseMode.off);
    c.read(widgetPageProvider.notifier).set(1);
    await _ride(t, v, DriveMode.sport, 38, 5.2);
    await s.shot('performance');
    c.read(widgetPageProvider.notifier).set(0);
    await _ride(t, v, DriveMode.normal, 0, 0);
    await _park(t, v);
    c.read(controlPanelOpenProvider.notifier).open();
    await _settle(t);
    await s.shot('control-panel');
    c.read(controlPanelOpenProvider.notifier).close();
    await _settle(t);
    c.read(appLauncherOpenProvider.notifier).open();
    await _settle(t);
    await s.shot('apps');
    c.read(appLauncherOpenProvider.notifier).close();
    await _settle(t);
    c.read(diagnosticsOpenProvider.notifier).open();
    await _settle(t);
    await s.shot('diagnostics');
    c.read(diagnosticsOpenProvider.notifier).close();
    await _settle(t);
    v.setCharging(true);
    await _settle(t);
    await s.shot('charging');
    v.setCharging(false);
    v.setLocked(true);
    await t.pump(const Duration(seconds: 6));
    await _settle(t);
    await s.shot('lock');
    await s.done();
  });

  // One shot per palette of every theme, riding at the same moment:
  // themes/<theme>-<palette>.png.
  for (final theme in themeRegistry) {
    testWidgets('theme ${theme.id}', timeout: Timeout.none, (t) async {
      final s = await _start(t, theme);
      for (final p in theme.palettes) {
        s.c.read(themeProvider.notifier).setTheme(p.palette);
        await _ride(t, s.v, DriveMode.normal, 52, 3.4);
        await s.shot('themes/${theme.id}-${p.id}');
      }
      await s.done();
    });
  }
}

class _Session {
  _Session(this.t, this.key, this.c, this.v);
  final WidgetTester t;
  final GlobalKey key;
  final ProviderContainer c;
  final VehicleNotifier v;

  Future<void> shot(String name) async {
    await t.pump();
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await b.toImage(pixelRatio: dpr);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      File('$out/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    final ex = t.takeException();
    // ignore: avoid_print
    print(ex == null ? '  $out/$name.png' : 'EXCEPTION $name: $ex');
  }

  Future<void> done() async {
    await t.pumpWidget(const SizedBox.shrink());
    t.view.reset();
  }
}

Future<_Session> _start(WidgetTester t, DashSkin theme) async {
  await _fonts();
  t.view.physicalSize = size;
  t.view.devicePixelRatio = dpr;
  final key = GlobalKey();
  await t.pumpWidget(RepaintBoundary(
    key: key,
    child: ProviderScope(
      overrides: [chosenSkinProvider.overrideWithValue(theme)],
      child: const OpenDashApp(),
    ),
  ));
  await t.pump();
  final c = ProviderScope.containerOf(t.element(find.byType(OpenDashApp)));
  final v = c.read(vehicleProvider.notifier);
  c.read(themeProvider.notifier).setTheme(theme.defaultNight.palette);
  await t.pump(const Duration(seconds: 3));
  v.setLocked(false);
  v.setBattery(82);
  await _park(t, v);
  return _Session(t, key, c, v);
}

Future<void> _park(WidgetTester t, VehicleNotifier v) async {
  v.setSpeed(0);
  v.setPower(0);
  v.setVehicleState(VehicleState.parked);
  v.setSideStand(true);
  await t.pump(const Duration(seconds: 6));
  await _settle(t);
}

Future<void> _ride(WidgetTester t, VehicleNotifier v, DriveMode mode, int speed, double kw) async {
  v.setVehicleState(VehicleState.ready);
  v.setSideStand(false);
  v.setDriveMode(mode);
  v.setSpeed(speed);
  v.setPower(kw);
  // Past the drive-mode toast.
  await t.pump(const Duration(seconds: 6));
  await _settle(t);
}

// Frame by frame, so a theme's moving art has eased to where it rests.
Future<void> _settle(WidgetTester t, [int ms = 600]) async {
  await t.pump();
  for (var gone = 0; gone < ms + 2400; gone += 33) {
    await t.pump(const Duration(milliseconds: 33));
  }
}

Future<void> _fonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      l.addFont(Future.value(ByteData.view(Uint8List.fromList(File(p).readAsBytesSync()).buffer)));
    }
    await l.load();
  }

  await load('Archivo', ['assets/fonts/Archivo-Variable.ttf']);
  await load('Barlow Condensed', [
    'assets/fonts/BarlowCondensed-Regular.ttf',
    'assets/fonts/BarlowCondensed-SemiBold.ttf',
  ]);
  await load('Chakra Petch', ['assets/fonts/ChakraPetch-Bold.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (root != null && icons.existsSync()) await load('MaterialIcons', [icons.path]);
}
