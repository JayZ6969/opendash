import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/themes/motion/pulse.dart';
import 'package:opendash/themes/registry.dart';

// A crash is blamed on a theme by the folder its code lives in; the Motion
// themes share lib/themes/motion, and once were looked for under their ids.
void main() {
  for (final t in themeRegistry) {
    test('${t.id}: its source folder exists', () {
      expect(Directory('lib${themeSource(t)}').existsSync(), isTrue, reason: themeSource(t));
    });
  }

  test("a stack through a Motion theme's code is that theme's", () {
    expect('package:opendash/themes/motion/pulse.dart:40:3'.contains(themeSource(const PulseTheme())), isTrue);
  });
}
