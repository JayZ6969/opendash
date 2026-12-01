import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_commands.dart';
import 'package:opendash/screens/locked/keypad.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/passcode_gate.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/theme/modal.dart';
import 'package:opendash/theme/tokens.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

import 'support.dart';

/// What core opens over a theme and waits on (the passcode gate, a confirm
/// card, the low-battery card) has to stand apart from the theme under it,
/// in every palette of every theme, a new one included. Until 2026-12-01 the
/// dash read through the gate at 2.3:1, its speed digit between the keys,
/// and a light confirm card on a light dash was a hairline.

/// The modals, opened on a dash stopped in READY.
final modals = <String, (String, void Function(ProviderContainer))>{
  'passcode gate': ('passcode-gate', (c) => c.read(passcodeGateProvider.notifier).request(purpose: 'Open Developer settings', onSuccess: () {})),
  'confirm card': ('trip-reset-dialog', (c) => c.read(tripResetProvider.notifier).open()),
  'low-battery card': ('low-battery-card', (c) => c.read(vehicleProvider.notifier).setNotice(vehicleCommands[189]!.notice(189))),
};

/// The theme with nothing drawn by the cluster: what a modal looks like
/// over an empty ground, to tell what reads through it.
class _Bare extends DashSkin {
  _Bare(this.base);
  final DashSkin base;
  @override
  String get id => base.id;
  @override
  String get name => base.name;
  @override
  List<PaletteSpec> get palettes => base.palettes;
  @override
  HostChoices get host => base.host;
  @override
  List<ProtectedRegion> get protectedRegions => base.protectedRegions;
  @override
  BackgroundSpec background(DashPalette p) => base.background(p);
  @override
  Widget buildCluster(ClusterKit kit) => const SizedBox.expand();
}

double _lum(int r, int g, int b) {
  double lin(int c) {
    final s = c / 255;
    return s <= 0.04045 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

Future<(Uint8List, ProviderContainer)> _open(WidgetTester tester, DashSkin skin, DashPalette palette, String modal) async {
  tester.view.physicalSize = const Size(1280, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: ProviderScope(overrides: [
      chosenSkinProvider.overrideWithValue(skin),
      shownThemeProvider.overrideWithValue(palette),
    ], child: const OpenDashApp()),
  ));
  final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
  await tester.pump(const Duration(seconds: 3));
  c.read(vehicleProvider.notifier).setLocked(false);
  await tester.pump(const Duration(seconds: 6));
  c.read(vehicleProvider.notifier)
    ..setVehicleState(VehicleState.ready)
    ..setBattery(18);
  await tester.pump(const Duration(seconds: 2));
  modals[modal]!.$2(c);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  late Uint8List out;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage();
    out = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  });
  return (out, c);
}

/// The 99th percentile contrast between the two frames where they differ:
/// the cluster as it reads through the backdrop.
double _bleed(Uint8List over, Uint8List bare) {
  final c = <double>[];
  for (var o = 0; o < over.length; o += 4) {
    if (over[o] == bare[o] && over[o + 1] == bare[o + 1] && over[o + 2] == bare[o + 2]) continue;
    final a = _lum(over[o], over[o + 1], over[o + 2]), b = _lum(bare[o], bare[o + 1], bare[o + 2]);
    c.add((math.max(a, b) + 0.05) / (math.min(a, b) + 0.05));
  }
  if (c.isEmpty) return 1;
  c.sort();
  return c[(c.length * 0.99).floor()];
}

void main() {
  setUpAll(loadDashFonts);

  final palettes = [
    for (final theme in themeRegistry)
      for (final p in theme.palettes) (id: '${theme.id}/${p.id}', palette: p.palette),
  ];

  group('every palette', () {
    for (final (:id, :palette) in palettes) {
      test('$id: nothing it draws reads through the backdrop', () {
        final colours = {
          'bone': palette.bone, 'ash': palette.ash, 'slate': palette.slate, 'eco': palette.eco, 'normal': palette.normal,
          'sport': palette.sport, 'hyper': palette.hyper, 'charging': palette.charging, 'parked': palette.parked,
          'critical': palette.critical, 'warning': palette.warning, 'brand': ?palette.brand,
        };
        final ground = DashModal.blend(palette.ink, palette.ink);
        final through = {
          for (final e in colours.entries)
            if (DashModal.contrastOf(DashModal.blend(palette.ink, e.value), ground) > DashModal.bleedCeiling)
              e.key: DashModal.contrastOf(DashModal.blend(palette.ink, e.value), ground).toStringAsFixed(2),
        };
        expect(through, isEmpty);
      });

      test('$id: a card stands off the backdrop and its text off the card', () {
        expect(DashModal.backdropContrast(DashModal.edge(palette), palette), greaterThanOrEqualTo(DashModal.edgeFloor));
        for (final (name, edge) in [('critical', palette.critical), ('warning', palette.warning)]) {
          expect(DashModal.backdropContrast(edge, palette), greaterThanOrEqualTo(DashModal.edgeFloor), reason: '$name edge');
        }
        expect(DashModal.contrastOf(palette.bone, palette.inkLift), greaterThanOrEqualTo(4.5), reason: 'text');
        expect(DashModal.contrastOf(palette.ink, palette.bone), greaterThanOrEqualTo(4.5), reason: 'a filled button');
      });
    }
  });

  for (final theme in themeRegistry) {
    for (final p in [theme.defaultNight, ?theme.defaultDay]) {
      for (final modal in modals.keys) {
        testWidgets('${theme.id} on ${p.id}: the $modal hides the dash under it, measured on the frame', (tester) async {
          final (over, _) = await _open(tester, theme, p.palette, modal);
          final (bare, _) = await _open(tester, _Bare(theme), p.palette, modal);
          expect(_bleed(over, bare), lessThanOrEqualTo(DashModal.bleedCeiling));
        });

        testWidgets('${theme.id} on ${p.id}: every target in the $modal is a control', (tester) async {
          await _open(tester, theme, p.palette, modal);
          final root = find.byKey(ValueKey(modals[modal]!.$1));
          expect(root, findsOneWidget);
          final small = <String>[];
          for (final e in find.descendant(of: root, matching: find.byType(GestureDetector)).evaluate()) {
            final w = e.widget as GestureDetector;
            if (w.onTap == null) continue;
            final r = tester.getRect(find.byElementPredicate((x) => identical(x, e)));
            final inKeypad = find.ancestor(of: find.byElementPredicate((x) => identical(x, e)), matching: find.byType(Keypad)).evaluate().isNotEmpty;
            final (h, wd) = inKeypad ? (DashTouch.critical, DashTouch.critical) : (DashTouch.control, DashTouch.min);
            if (r.height < h - 0.5 || r.width < wd - 0.5) small.add('${w.key ?? w.child.runtimeType} ${r.size}');
          }
          expect(small, isEmpty);
        });
      }

      testWidgets('${theme.id} on ${p.id}: the gate keeps the lock screen keys, their look and their place', (tester) async {
        await _open(tester, theme, p.palette, 'passcode gate');
        final keys = tester.getRect(find.byType(Keypad));
        expect(keys.size, Size(Keypad.width, Keypad.height), reason: 'full size, never scaled down');
        expect(tester.widget<Keypad>(find.byType(Keypad)).style, theme.host.lock);
        final text = tester.getRect(find.byKey(const ValueKey('gate-purpose')));
        expect(text.overlaps(keys.inflate(24)), isFalse);
        expect(keys.left >= 0 && keys.right <= 1280 && keys.top >= 0 && keys.bottom <= 768, isTrue);
      });
    }
  }

  testWidgets('a backdrop the dash reads through fails: the measurement can see it', (tester) async {
    final theme = themeRegistry.first;
    final p = theme.defaultNight;
    final (over, _) = await _open(tester, theme, p.palette, 'passcode gate');
    final (bare, _) = await _open(tester, _Bare(theme), p.palette, 'passcode gate');
    // The old 0.7 backdrop: the cluster at 30 % instead of 8 %.
    final boosted = Uint8List.fromList([
      for (var o = 0; o < over.length; o++) o % 4 == 3 ? 255 : (bare[o] + (over[o] - bare[o]) * 3.75).round().clamp(0, 255),
    ]);
    expect(_bleed(boosted, bare), greaterThan(DashModal.bleedCeiling));
  });

  test('DashScrim.backdrop is what the modal rules were measured at', () {
    expect(DashScrim.backdrop, greaterThanOrEqualTo(0.9));
  });
}

