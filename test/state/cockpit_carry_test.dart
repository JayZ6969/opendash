import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/cockpit_carry.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/state/pack_store.dart';
import 'package:opendash/state/theme_choice.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The flag stays off until Cockpit's code is removed; these run it forced on.
void main() {
  late Directory files;
  final bytes = File('assets/packs/cockpit.odtheme').readAsBytesSync();
  final carried = CockpitCarry.storedId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsService.resetForTest();
    await PrefsService.init();
    PackRegistry.clear();
    files = Directory.systemTemp.createTempSync('carry');
  });
  tearDown(() {
    PackRegistry.clear();
    files.deleteSync(recursive: true);
  });

  void keep(Map<String, Object?> choice) => PrefsService.setString(PrefsKeys.themeChoice, jsonEncode(choice));
  Map<String, dynamic> kept() => jsonDecode(PrefsService.getString(PrefsKeys.themeChoice, '')) as Map<String, dynamic>;

  test('is off: nothing is carried while Cockpit is code', () {
    expect(carryCockpit, isFalse);
    keep({'v': 1, 'theme': 'cockpit', 'palette': 'cockpit', 'day': 'cockpit-light', 'night': 'cockpit', 'overrides': {'accents': {}}});
    CockpitCarry.atBoot(store: PackStore(files), bytes: bytes);
    expect(PackStore(files).index(), isEmpty);
    expect(kept()['theme'], 'cockpit');
  });

  test('a rider who kept Cockpit gets the carried pack, their palettes and accents with it', () {
    keep({
      'v': 1,
      'theme': 'cockpit',
      'palette': 'cockpit-light',
      'day': 'cockpit-light',
      'night': 'cockpit',
      'overrides': {'accents': {'SPORT': 0xFF112233}, 'kept': {'cockpit': {'ECO': 0xFF445566}}},
      'others': {'apex': {'theme': 'apex', 'palette': 'apex'}},
    });
    CockpitCarry.atBoot(store: PackStore(files), bytes: bytes, enabled: true);
    final stored = PackStore(files).index().single;
    expect(stored.storedId, carried);
    expect(stored.origin, 'Gallery');
    final c = kept();
    expect(c['theme'], carried);
    expect([c['palette'], c['day'], c['night']], ['cockpit-light', 'cockpit-light', 'cockpit']);
    expect(c['overrides'], {'accents': {'SPORT': 0xFF112233}, 'kept': {'cockpit': {'ECO': 0xFF445566}}});
    expect((c['others'] as Map).keys, ['apex']);
    PackRegistry.atBoot(store: PackStore(files));
    final t = themeById(carried);
    expect(t.id, carried);
    expect(t.name, 'Cockpit');
    expect(ThemeChoice.load().palette, 'cockpit-light');
    expect(ThemeChoice.load().accents, {'SPORT': 0xFF112233});
  });

  test('runs once', () {
    keep({'v': 1, 'theme': 'cockpit', 'palette': 'cockpit', 'day': 'cockpit-light', 'night': 'cockpit', 'overrides': {'accents': {}}});
    CockpitCarry.atBoot(store: PackStore(files), bytes: bytes, enabled: true);
    PackStore(files).remove(carried);
    keep({'v': 1, 'theme': 'cockpit', 'palette': 'cockpit', 'day': 'cockpit-light', 'night': 'cockpit', 'overrides': {'accents': {}}});
    CockpitCarry.atBoot(store: PackStore(files), bytes: bytes, enabled: true);
    expect(PackStore(files).index(), isEmpty);
  });

  test('anyone else is left alone, and never gets it', () {
    keep({'v': 1, 'theme': 'apex', 'palette': 'apex', 'day': 'apex-light', 'night': 'apex', 'overrides': {'accents': {}}, 'others': {'cockpit': {'palette': 'cockpit'}}});
    CockpitCarry.atBoot(store: PackStore(files), bytes: bytes, enabled: true);
    expect(PackStore(files).index(), isEmpty);
    expect(kept()['theme'], 'apex');
  });

  test('only the APK\'s own bytes are read as a bundled pack; anything else under that id is not', () {
    keep({'v': 1, 'theme': 'cockpit', 'palette': 'cockpit', 'day': 'cockpit-light', 'night': 'cockpit', 'overrides': {'accents': {}}});
    final changed = utf8.encode(utf8.decode(bytes).replaceFirst('"name": "Cockpit"', '"name": "Cockpit!"'));
    CockpitCarry.atBoot(store: PackStore(files), bytes: changed, enabled: true, carriedBytes: bytes);
    expect(PackStore(files).index(), isEmpty, reason: 'the bytes are not the carried pack');
    expect(kept()['theme'], 'cockpit');
  });
}
