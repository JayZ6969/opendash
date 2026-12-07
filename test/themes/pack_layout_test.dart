import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/ground.dart';
import 'package:opendash/themes/engine/art/motion_art.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/pack/pack_theme.dart';

import '../conformance/support.dart';
import '../theme_pack/fixture_packs.dart';

/// The text a keyed pack element draws, and its colour.
(String, Color?) _text(WidgetTester tester, String key) {
  final t = tester.widget<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)).first);
  return (t.data!, t.style?.color);
}

String _key(Pack pack, bool Function(PackElement) test) {
  final all = <PackElement>[];
  void walk(List<PackElement> l) {
    for (final e in l) {
      all.add(e);
      if (e is PackControl) walk(e.inner.toList());
      if (e is PackPages) e.pages.forEach(walk);
    }
  }

  walk([...(pack.dash as PackElements).elements, ...?pack.charging, ...?pack.lock?.elements]);
  return packElementKey(all.firstWhere(test));
}

void main() {
  setUpAll(loadDashFonts);
  final theme = fixtureTheme('full.odtheme');
  final pack = theme.layout!;
  String bound(String b) => _key(pack, (e) => e is PackReadout && e.bind == b);

  test('a layout pack is a theme of its own: its host, its regions, no base', () {
    expect(theme.base, isNull);
    expect(theme.host.quickControls, QuickControlsPull.topPull);
    expect(theme.host.appsEntry, {AppsEntry.swipeUp, AppsEntry.clusterKey});
    expect(theme.host.shade, isNotNull);
    expect(theme.ownPicture, isTrue);
    expect(theme.protectedRegions.map((r) => r.id), contains(contains('readout hero.text')));
    expect(theme.preview(theme.defaultNight.palette), isNotNull);
  });

  testWidgets('the dash draws each element where the pack put it, read through the kit', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: theme);
    d.vehicle
      ..setVehicleState(VehicleState.ready)
      ..setSpeed(42);
    await d.settle();
    expect(d.container.read(activeSkinProvider).id, theme.id);
    expect(_text(tester, bound('hero.text')).$1, '42');
    final hero = d.rect(bound('hero.text'))!;
    for (final (got, want) in [(hero.left, 480.0), (hero.top, 300.0), (hero.width, 320.0), (hero.height, 180.0)]) {
      expect(got, closeTo(want, 0.01));
    }
    for (final k in ['mode-badge', 'trip-key', 'temps-key', 'apps-key', 'pack-right-dot-0', 'pack-right-dot-1']) {
      expect(d.rect(k), isNotNull, reason: k);
    }
    expect(find.byKey(const ValueKey('motion-art')), findsOneWidget);
    expect(find.byType(ArtLayer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('core\'s state colours win over the pack\'s: a battery at 5 % is drawn critical', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: theme);
    d.vehicle.setBattery(5);
    await d.settle();
    final p = d.container.read(activeSkinProvider).defaultNight.palette;
    final (text, color) = _text(tester, bound('battery.soc'));
    expect(text, '5%');
    expect(color, isNot(p.bone));
    expect(color, anyOf(p.critical, d.container.read(activeSkinProvider).defaultDay!.palette.critical));
  });

  testWidgets('what lies in the alert\'s reach gives way while a banner is up', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: theme);
    expect(d.rect(bound('clock')), isNotNull);
    d.vehicle
      ..setFault(true)
      ..setFaultCode('P0A1F');
    await d.settle();
    expect(d.rect('alert-banner'), isNotNull);
    expect(d.rect(bound('clock')), isNull);
    expect(d.rect(bound('hero.text')), isNotNull);
  });

  testWidgets('an element with a when shows only then', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: theme);
    await tester.tap(find.byKey(const ValueKey('pack-right-dot-1')));
    await d.settle();
    final title = bound('media.title');
    expect(d.rect(title), isNull);
    d.vehicle.setMediaPlaying(true);
    await d.settle();
    expect(d.rect(title), isNotNull);
  });

  testWidgets('the charging face and the lock face are the pack\'s', (tester) async {
    final d = await Dash.boot(tester, profiles.first, theme: theme);
    d.vehicle.setCharging(true);
    await d.settle();
    expect(d.rect(bound('charging.soc')), isNotNull);
    d.vehicle
      ..setCharging(false)
      ..setLocked(true);
    await d.settle();
    expect(d.rect(bound('lock.time')), isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a picture element is the stored picture, drawn by core', (tester) async {
    await Dash.boot(tester, profiles.first, theme: theme);
    final images = tester.widgetList<Image>(find.byType(Image)).where((i) => i.image is FileImage).toList();
    expect(images.map((i) => (i.image as FileImage).file.path), contains('/no-such-file/badge.png'));
  });

  for (final picture in [false, true]) {
    testWidgets('the scrim the check found is drawn under its element ${picture ? 'over a picture' : 'and not over a gradient'}', (tester) async {
      final hero = (pack.dash as PackElements).elements.whereType<PackReadout>().firstWhere((e) => e.bind == 'hero.text');
      final scrimmed = fixtureTheme('full.odtheme', scrims: {hero.path: 0.3});
      final d = await Dash.boot(tester, profiles.first, theme: scrimmed, overrides: [
        if (picture) groundProvider.overrideWith((ref) => const ImageBackground('/no-such-file/sky.png')),
      ]);
      final scrim = find.byKey(ValueKey('scrim-${packElementKey(hero)}'));
      expect(scrim, picture ? findsOneWidget : findsNothing);
      if (picture) expect(tester.widget<ColoredBox>(scrim).color.a, closeTo(0.3, 0.01));
    });
  }
}
