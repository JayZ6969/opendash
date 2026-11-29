import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A theme draws; it does not read the scooter or command it. It gets that
/// from what it can import: Flutter, its own folder and the theme API,
/// which names no provider and no notifier.
final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);

List<String> importsOf(File f) => [for (final m in _import.allMatches(f.readAsStringSync())) m.group(1)!];

void main() {
  final themes = Directory('lib/themes').listSync().whereType<Directory>().where((d) => !d.path.endsWith('/engine')).toList();

  test('there is at least Classic to check', () {
    expect(themes.map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last), contains('classic'));
  });

  for (final dir in themes) {
    final id = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
    test('$id imports only Flutter, its own folder and the theme API', () {
      final bad = <String>[];
      for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        for (final uri in importsOf(f)) {
          final ok = uri.startsWith('dart:') ||
              uri.startsWith('package:flutter/') ||
              uri.startsWith('package:material_ui/') ||
              uri == '../engine/theme_api.dart' ||
              uri == '../../engine/theme_api.dart' ||
              (!uri.contains(':') && !uri.startsWith('../'));
          if (!ok) bad.add('${f.path}: $uri');
        }
      }
      expect(bad, isEmpty);
    });
  }

  test('the theme API itself reaches no state, provider or service', () {
    expect(importsOf(File('lib/themes/engine/theme_api.dart')),
        unorderedEquals(['package:flutter/foundation.dart', 'package:flutter/widgets.dart', '../../theme/dash_theme.dart', '../../theme/dash_theme.dart']));
    expect(importsOf(File('lib/theme/dash_theme.dart')), unorderedEquals(['dart:ui', '../models/vehicle_data.dart']));
  });
}
