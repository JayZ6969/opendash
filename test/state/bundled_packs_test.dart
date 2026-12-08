// The themes shipped as packs. One that does not read or build has no code
// theme behind it, so this fails the suite before that can ship.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/bundled_packs.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/themes/pack/pack_theme.dart';
import 'package:opendash/themes/registry.dart';

void main() {
  tearDown(BundledPacks.debugLoadFromDisk);

  test('every bundled pack reads and builds, under its plain id, in the registry\'s order', () {
    BundledPacks.debugLoadFromDisk();
    expect([for (final t in BundledPacks.themes()) t.id], BundledPacks.ids);
    expect(BundledPacks.failed, isEmpty);
    expect([for (final t in themeRegistry) t.id], ['classic', ...BundledPacks.ids]);
    for (final id in BundledPacks.ids) {
      final t = themeById(id);
      expect(t, isA<PackTheme>(), reason: id);
      expect((t as PackTheme).bundled, isTrue);
      expect(t.layout!.version, greaterThanOrEqualTo(1), reason: 'a bundled pack keeps a version');
      expect(t.preview(t.defaultNight.palette), isNotNull);
      expect(t.preview(t.defaultNight.palette).runtimeType.toString(), isNot('PackPreview'), reason: 'its own card picture, as before');
      expect(t.credits, isNotNull);
    }
    expect({for (final id in const ['pulse', 'ember', 'blades', 'ribbon', 'terrain']) themeById(id).family?.id}, {'motion'});
    expect(themeById('apex').tour!.panel!.names, ['battery', 'performance', 'today']);
  });

  test('a pack that does not read is left out and named; its id is then Classic\'s', () {
    BundledPacks.debugSet('apex', utf8.encode('{"format": 1'));
    expect([for (final t in BundledPacks.themes()) t.id], BundledPacks.ids.skip(1));
    expect(BundledPacks.failed, ['apex']);
    BundledPacks.debugSet('pulse', null);
    BundledPacks.themes();
    expect(BundledPacks.failed, ['apex', 'pulse']);
    // An id nothing answers to resolves to Classic, the code theme.
    expect(themeById('no-such-theme').id, 'classic');
    expect(themeById('no-such-theme'), same(codeClassic));
  });

  test('reading and building them all stays cheap', () {
    final bytes = {for (final id in BundledPacks.ids) id: File('assets/packs/$id.odtheme').readAsBytesSync()};
    final clock = Stopwatch()..start();
    for (final b in bytes.values) {
      expect(PackRegistry.bundled(b), isNotNull);
    }
    // ignore: avoid_print
    print('${bytes.length} bundled packs parsed and built in ${clock.elapsedMilliseconds} ms (test machine, unoptimised)');
    expect(clock.elapsedMilliseconds, lessThan(1500));
  });
}
