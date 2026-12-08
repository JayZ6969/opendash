// The gate before a code theme is deleted: each bundled pack drawn beside
// the code theme it ports, in every scene the renderer draws, on both
// panels, in each palette, and the share of pixels that differ. The share
// is pinned per scene (frame_budget.json) so a change that moves a pack
// further from its theme fails here; the owner looks at the pictures and
// decides whether the code theme may go.
//
//   flutter test test/conformance/frame_compare_test.dart --dart-define=OUT=<folder>
//
// writes code | pack | difference PNGs per scene and summary.txt per theme.
// --dart-define=WRITE_BUDGET=true rewrites the budget from what is measured;
// --dart-define=ONLY=<id> limits the run to one theme.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/themes/engine/art/motion_art.dart';
import 'package:opendash/themes/engine/core_kit.dart';
import 'package:opendash/themes/engine/theme_api.dart';

import '../theme_pack/bundled/ports.dart';
import '../tools/render_pack_test.dart' as render;
import 'support.dart';

const _out = String.fromEnvironment('OUT');
const _writeBudget = bool.fromEnvironment('WRITE_BUDGET');
const _only = String.fromEnvironment('ONLY');

final _budgetFile = File('test/conformance/frame_budget.json');

/// A pixel differs when a channel is more than this apart: antialiased
/// edges of the same shape drawn two ways stay under it.
const _tolerance = 24;

/// How far a scene may drift past its budget, in percent of the panel.
const _slack = 0.5;

Future<Uint8List> _frame(WidgetTester tester, DisplayProfile profile) async {
  final view = tester.binding.renderViews.first;
  late Uint8List out;
  await tester.runAsync(() async {
    final layer = view.debugLayer! as OffsetLayer;
    final img = await layer.toImage(Offset.zero & profile.pixels);
    out = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    img.dispose();
  });
  return out;
}

Future<Uint8List> _render(WidgetTester tester, DisplayProfile profile, DashSkin theme, String palette, String face, void Function(Dash) scene) async {
  // Each render starts as a first start: what one left in the settings (the
  // trip showing this ride, a notice already given) is not the other's.
  PrefsService.resetForTest();
  final d = await Dash.boot(tester, profile, theme: theme);
  d.container.read(themeProvider.notifier).setTheme(theme.palette(palette)!.palette, toast: false);
  if (face == 'lock') d.vehicle.setLocked(true);
  if (face == 'charging') d.vehicle.setCharging(true);
  await d.settle();
  scene(d);
  await d.settle();
  await tester.pump(const Duration(seconds: 2));
  // Moving art is compared at rest: what it has eased to, its own motion at
  // its start, whatever each render's frames did before.
  for (final s in tester.stateList(find.byType(ArtLayer))) {
    (s as dynamic).rest();
  }
  await tester.pump(const Duration(milliseconds: 40));
  return _frame(tester, profile);
}

/// The share of pixels that differ, and a picture of where: the code
/// theme's frame greyed, the differing pixels in magenta.
(double, Uint8List) _compare(Uint8List a, Uint8List b) {
  final diff = Uint8List(a.length);
  var differ = 0;
  for (var o = 0; o < a.length; o += 4) {
    final d = [for (var c = 0; c < 3; c++) (a[o + c] - b[o + c]).abs()].reduce((x, y) => x > y ? x : y);
    if (d > _tolerance) {
      differ++;
      diff
        ..[o] = 255
        ..[o + 1] = 0
        ..[o + 2] = 255;
    } else {
      final g = (a[o] * 0.3 + a[o + 1] * 0.59 + a[o + 2] * 0.11) ~/ 3;
      diff
        ..[o] = g
        ..[o + 1] = g
        ..[o + 2] = g;
    }
    diff[o + 3] = 255;
  }
  return (100 * differ / (a.length / 4), diff);
}

Future<ui.Image> _image(Uint8List rgba, Size size) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, size.width.toInt(), size.height.toInt(), ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

/// Code | pack | difference, side by side, as PNG.
Future<Uint8List> _sideBySide(List<Uint8List> frames, Size size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final (i, f) in frames.indexed) {
    final img = await _image(f, size);
    canvas.drawImage(img, Offset(i * size.width, 0), Paint());
    img.dispose();
  }
  final pic = recorder.endRecording();
  final img = await pic.toImage(size.width.toInt() * frames.length, size.height.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return png!.buffer.asUint8List();
}

String _file(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

/// Theme id, then `<panel> <palette>: <scene>`: the share that differs.
Map<String, Map<String, double>> readBudget() {
  if (!_budgetFile.existsSync()) return {};
  final j = jsonDecode(_budgetFile.readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in j.entries) key: {for (final MapEntry(key: k, value: v) in (value as Map<String, dynamic>).entries) k: (v as num).toDouble()},
  };
}

void main() {
  setUpAll(loadDashFonts);
  final budget = readBudget();
  final measured = <String, Map<String, double>>{};
  final out = _out.isEmpty ? null : (Directory(_out)..createSync(recursive: true));

  tearDownAll(() {
    if (_writeBudget) {
      final all = {...budget, ...measured};
      final sorted = {
        for (final id in all.keys.toList()..sort())
          id: {for (final k in all[id]!.keys.toList()..sort()) k: double.parse(all[id]![k]!.toStringAsFixed(2))},
      };
      _budgetFile.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(sorted)}\n');
    }
    if (out == null) return;
    for (final MapEntry(key: id, value: scenes) in measured.entries) {
      final worst = scenes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      final mean = scenes.values.fold(0.0, (a, b) => a + b) / scenes.length;
      File('${out.path}/$id/summary.txt').writeAsStringSync([
        '$id: the pack against the code theme, ${scenes.length} frames, ${mean.toStringAsFixed(1)} % of pixels differ on average',
        '',
        for (final e in worst) '${e.value.toStringAsFixed(2).padLeft(6)} %  ${e.key}',
      ].join('\n'));
    }
  });

  for (final id in portedThemes.keys) {
    if (_only.isNotEmpty && _only != id) continue;
    final code = portedThemes[id]!;
    // From the builder, which bundled_packs_test holds the asset equal to.
    final pack = PackRegistry.bundled(utf8.encode(encodePack(portOf(id))))!;
    group(id, () {
      for (final profile in profiles) {
        for (final palette in code.palettes) {
          for (final MapEntry(key: name, value: (face, scene)) in render.scenes.entries) {
            if (face == 'charging' && code.buildChargingFace(CoreKit(code.defaultNight.palette)) == null && pack.layout!.charging == null) {
              // Core draws both: nothing of the theme's to compare.
              continue;
            }
            final key = '${profile.name} ${palette.id}: $name';
            // Each in a test of its own: a second start in one test is not
            // a first start (a notice already given, a timer still due).
            Uint8List? theirs;
            testWidgets('$key (the code theme)', (tester) async {
              theirs = await _render(tester, profile, code, palette.id, face, scene);
              expect(tester.takeException(), isNull);
            });
            testWidgets(key, (tester) async {
              final a = theirs ?? fail('the code theme was not drawn first');
              final b = await _render(tester, profile, pack, palette.id, face, scene);
              expect(tester.takeException(), isNull);
              final (share, diff) = _compare(a, b);
              (measured[id] ??= {})[key] = share;
              if (out != null) {
                final dir = Directory('${out.path}/$id')..createSync(recursive: true);
                final png = await tester.runAsync(() => _sideBySide([a, b, diff], profile.pixels));
                File('${dir.path}/${_file(key)}.png').writeAsBytesSync(png!);
              }
              if (_writeBudget) return;
              final allowed = budget[id]?[key];
              expect(allowed, isNotNull, reason: 'no budget for $id $key: run with --dart-define=WRITE_BUDGET=true');
              expect(share, lessThanOrEqualTo(allowed! + _slack), reason: '$id $key: ${share.toStringAsFixed(2)} % differ, the budget is $allowed %');
            });
          }
        }
      }
    });
  }
}
