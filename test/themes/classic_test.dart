import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme/dash_theme.dart';
import 'package:opendash/themes/classic/classic_theme.dart';
import 'package:opendash/themes/engine/core_kit.dart' show classicShortcutSize;
import 'package:opendash/themes/registry.dart';
import 'package:opendash/widgets/controls/trunk_button.dart';
import 'package:opendash/widgets/gauges/speed_dial.dart';
import 'package:opendash/widgets/indicators/mode_ladder.dart';
import 'package:opendash/widgets/panel/widget_panel.dart';

void main() {
  test('Classic places the widgets where they have always been', () {
    expect(ClassicLayout.dialWidth, SpeedDial.size.width);
    expect(ClassicLayout.powerBarTop, ClassicLayout.dialTop + SpeedDial.center.dy + 118);
    expect(ClassicLayout.ladderBottom, ModeLadder.bottom);
    expect(ClassicLayout.panelLeft, WidgetPanel.left);
    expect(ClassicLayout.panelTop, WidgetPanel.top);
    expect(ClassicLayout.shortcutLeft, ClassicLayout.leftColumn);
    expect(ClassicLayout.trunkLeft, ClassicLayout.shortcutLeft + classicShortcutSize.width + 12);
    expect(ClassicLayout.trunkLeft + TrunkButton.width, ClassicLayout.dialLeft);
    expect(classicShortcutSize, const Size(TrunkButton.width, TrunkButton.height));
    expect(ClassicLayout.keyWidth, TrunkButton.width);
  });

  test('Classic is first in the registry, and its palettes are the old built-ins in order', () {
    expect(themeRegistry.first.id, 'classic');
    expect([for (final p in classicTheme.palettes) p.palette], DashTheme.builtIn);
    expect(classicTheme.palettes.map((p) => p.id).toSet(), hasLength(DashTheme.builtIn.length));
    expect(classicTheme.defaultNight.id, 'dark');
    expect(classicTheme.defaultDay?.id, 'light');
  });

  test('every registered theme has valid host choices and a unique id', () {
    final ids = <String>{};
    for (final t in themeRegistry) {
      expect(t.host.validate(), isEmpty, reason: t.id);
      expect(ids.add(t.id), isTrue, reason: t.id);
    }
  });
}
