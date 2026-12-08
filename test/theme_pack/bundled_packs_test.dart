// The bundled packs (assets/packs/), checked at build time as the spec asks:
// they are what the builder makes, they pass the pack check, and while a
// code theme is still in the tree they carry its id, palettes and host
// choices. They
// are not checked again on the scooter.
//
//   flutter test test/theme_pack/bundled_packs_test.dart --dart-define=WRITE_PACKS=true
//
// rewrites them from test/theme_pack/bundled/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/theme_pack/pack_check.dart';
import 'package:opendash/theme_pack/pack_format.dart';
import 'package:opendash/themes/engine/theme_api.dart';

import '../conformance/support.dart';
import 'bundled/ports.dart';

const _write = bool.fromEnvironment('WRITE_PACKS');

Object _ground(BackgroundSpec g) => switch (g) {
      SolidBackground(:final color) => ['solid', color.toARGB32()],
      GradientBackground(:final colors, :final stops, :final begin, :final end) => ['gradient', [for (final c in colors) c.toARGB32()], stops, '$begin', '$end'],
      _ => g.runtimeType.toString(),
    };

void main() {
  setUpAll(loadDashFonts);

  for (final id in portIds) {
    group(id, () {
      final file = File('assets/packs/$id.odtheme');

      test('is what the builder makes from the code theme', () {
        final made = encodePack(portOf(id));
        if (_write) file.writeAsStringSync(made);
        expect(file.existsSync(), isTrue, reason: 'run with --dart-define=WRITE_PACKS=true');
        expect(file.readAsStringSync(), made, reason: 'run with --dart-define=WRITE_PACKS=true to bring it up to date');
      });

      test('passes the pack check', () {
        final parsed = parsePack(file.readAsBytesSync(), bundled: true);
        expect(parsed.refusals, isEmpty, reason: parsed.refusals.join('\n'));
        final checked = checkPackFully(parsed.pack!);
        expect(checked.refusals, isEmpty, reason: checked.refusals.join('\n'));
      });

      test('is its theme: the plain id, the palettes, the host choices', skip: portedThemes.containsKey(id) ? false : 'its code theme is deleted: the pack is the theme', () {
        final code = portedThemes[id]!;
        final pack = PackRegistry.bundled(file.readAsBytesSync())!;
        expect(pack.id, id);
        expect(pack.name, code.name);
        expect(pack.family?.id, code.family?.id);
        expect([for (final p in pack.palettes) p.id], [for (final p in code.palettes) p.id]);
        for (final (i, p) in pack.palettes.indexed) {
          final c = code.palettes[i].palette;
          expect(
            [p.palette.ink, p.palette.inkLift, p.palette.bone, p.palette.ash, p.palette.slate, p.palette.eco, p.palette.normal, p.palette.sport, p.palette.hyper, p.palette.charging, p.palette.parked, p.palette.critical, p.palette.warning, p.palette.brand, p.palette.diy],
            [c.ink, c.inkLift, c.bone, c.ash, c.slate, c.eco, c.normal, c.sport, c.hyper, c.charging, c.parked, c.critical, c.warning, c.brand, c.diy],
            reason: p.id,
          );
          expect(_ground(pack.background(p.palette)), _ground(code.background(c)), reason: '${p.id} ground');
        }
        final h = pack.host, ch = code.host;
        expect(
          [h.statusStrip, h.quickControls, h.appsEntry, h.telltales, h.nav, h.settingsKey, h.shade?.radius, h.shade?.fontFamily, h.shade?.accent],
          [ch.statusStrip, ch.quickControls, ch.appsEntry, ch.telltales, ch.nav, ch.settingsKey, ch.shade?.radius, ch.shade?.fontFamily, ch.shade?.accent],
        );
        expect(
          [h.lock.keyShape, h.lock.slantedSlots, h.lock.fontFamily, h.lock.accent, h.lock.buttonRadius, h.lock.filledButtons, h.lock.upperCase, h.lock.emergencyHeight],
          [ch.lock.keyShape, ch.lock.slantedSlots, ch.lock.fontFamily, ch.lock.accent, ch.lock.buttonRadius, ch.lock.filledButtons, ch.lock.upperCase, ch.lock.emergencyHeight],
        );
        expect([h.settings.fontFamily, h.settings.accent, h.settings.header, h.settings.radius, h.settings.slanted, h.settings.filled, h.settings.upperCase],
            [ch.settings.fontFamily, ch.settings.accent, ch.settings.header, ch.settings.radius, ch.settings.slanted, ch.settings.filled, ch.settings.upperCase]);
        expect([h.chrome.fontFamily, h.chrome.upperCase], [ch.chrome.fontFamily, ch.chrome.upperCase]);
        expect([h.volume.style, h.volume.at, h.volume.fontFamily, h.volume.accent, h.volume.onCharging],
            [ch.volume.style, ch.volume.at, ch.volume.fontFamily, ch.volume.accent, ch.volume.onCharging]);
        expect([h.badge?.top, h.badge?.onCharging], [ch.badge?.top, ch.badge?.onCharging]);
        expect(h.noticeAt, ch.noticeAt);
        expect([h.lock.faceLeft, h.lock.keypadRect], [ch.lock.faceLeft, ch.lock.keypadRect]);
        expect([pack.tour?.mode, pack.tour?.shortcutKey, pack.tour?.panel?.id, pack.tour?.panel?.names, pack.tour?.panel?.trip],
            [code.tour?.mode, code.tour?.shortcutKey, code.tour?.panel?.id, code.tour?.panel?.names, code.tour?.panel?.trip]);
        expect([for (final p in pack.palettes) p.palette.name], [for (final p in code.palettes) p.palette.name]);
      });
    });
  }

  test('every bundled pack is listed, and nothing else is in the folder', () {
    final files = {for (final f in Directory('assets/packs').listSync()) f.uri.pathSegments.last};
    expect(files, {for (final id in portIds) '$id.odtheme'});
  });

  test('the bundled packs are assets of the app', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/packs/'));
  });

  test('a bundled pack read as an installed one is refused: its id is a built-in theme\'s', () {
    final bytes = File('assets/packs/apex.odtheme').readAsBytesSync();
    expect(parsePack(bytes).refusals.map((r) => r.where), contains('id'));
    expect(jsonDecode(utf8.decode(bytes))['id'], 'apex');
  });
}
