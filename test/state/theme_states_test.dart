import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/ota_state.dart';
import 'package:opendash/state/theme_choice.dart';
import 'package:opendash/state/theme_states.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  ProviderContainer start(List<Map<String, Object?>> themes, {bool beta = false, String kept = 'classic'}) {
    ThemeChoice.defaultsFor(themeById(kept)).save();
    final c = ProviderContainer(overrides: [
      catalogThemesProvider.overrideWithValue(themes),
      betaChannelProvider.overrideWithValue(beta),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  // These are about Classic and Apex against the catalogue each test hands
  // in; a theme it leaves out is stable, which the first test covers.
  const underTest = {'classic', 'apex'};
  List<String> selectable(ProviderContainer c) => [for (final t in c.read(selectableThemesProvider)) if (underTest.contains(t.id)) t.id];

  const apexBeta = {'id': 'apex', 'name': 'Apex', 'channel': 'beta', 'minOpenDash': 40001};
  const apexWithdrawn = {'id': 'apex', 'name': 'Apex', 'withdrawn': true, 'message': 'Gauges drift; a fix is coming.'};

  test('states cover every registered theme; one the catalogue leaves out is stable and not withdrawn', () {
    final s = start([apexBeta]).read(themeStatesProvider);
    expect(s.keys, unorderedEquals(themeRegistry.map((t) => t.id)));
    expect(s['classic'], const ThemeState());
    expect(s['apex'], const ThemeState(channel: 'beta'));
    expect(start([]).read(themeStatesProvider)['apex'], const ThemeState());
  });

  test('a withdrawn theme carries its message', () {
    expect(start([apexWithdrawn]).read(themeStatesProvider)['apex'],
        const ThemeState(withdrawn: true, message: 'Gauges drift; a fix is coming.'));
  });

  test('a catalogue theme id not in the registry is ignored', () {
    final c = start([
      {'id': 'neon', 'name': 'Neon', 'minOpenDash': 50000},
      {'id': 'neon-beta', 'name': 'Neon', 'channel': 'beta', 'minOpenDash': 50000},
    ], beta: true);
    expect(c.read(themeStatesProvider).keys, isNot(contains('neon')));
    expect(selectable(c), ['classic', 'apex']);
  });

  group('a channel this build does not know fails closed', () {
    const apexNightly = {'id': 'apex', 'name': 'Apex', 'channel': 'nightly'};

    test('kept as it is, not taken for stable', () {
      final s = start([apexNightly]).read(themeStatesProvider)['apex']!;
      expect(s, const ThemeState(channel: 'nightly'));
      expect(s.beta, isFalse);
    });

    test('refused to stable and beta riders alike, as off their channel', () {
      for (final beta in [false, true]) {
        final c = start([apexNightly], beta: beta);
        expect(c.read(themeRefusalProvider('apex')), 'channel', reason: 'beta: $beta');
        expect(selectable(c), ['classic'], reason: 'beta: $beta');
      }
    });

    test('listed only as the rider\'s current theme', () {
      final c = start([apexNightly], kept: 'apex');
      expect(c.read(themeRefusalProvider('apex')), isNull);
      expect(selectable(c), ['classic', 'apex']);
    });

    test('a channel that is not even a string is refused too', () {
      expect(start([{'id': 'apex', 'name': 'Apex', 'channel': 2}], beta: true).read(themeRefusalProvider('apex')), 'channel');
    });

    test('Classic is exempt', () {
      expect(selectable(start([{'id': 'classic', 'name': 'Classic', 'channel': 'nightly'}])), contains('classic'));
    });
  });

  test('Classic is always selectable, whatever the catalogue says of it', () {
    final c = start([
      {'id': 'classic', 'name': 'Classic', 'channel': 'beta', 'withdrawn': true},
    ]);
    expect(selectable(c), contains('classic'));
  });

  test('a beta theme is selectable on the beta channel only', () {
    expect(selectable(start([apexBeta])), ['classic']);
    expect(selectable(start([apexBeta], beta: true)), ['classic', 'apex']);
  });

  test('a withdrawn theme is selectable by nobody, not even the rider on it', () {
    expect(selectable(start([apexWithdrawn], beta: true)), ['classic']);
    expect(selectable(start([apexWithdrawn], kept: 'apex')), ['classic']);
  });

  test('leaving beta keeps the current beta theme', () {
    expect(selectable(start([apexBeta], kept: 'apex')), ['classic', 'apex']);
  });

  test('refusals say why: withdrawn, or off the channel; never for the current theme or Classic', () {
    final stable = start([apexBeta]);
    expect(stable.read(themeRefusalProvider('apex')), 'channel');
    expect(stable.read(themeRefusalProvider('classic')), isNull);
    expect(start([apexBeta], kept: 'apex').read(themeRefusalProvider('apex')), isNull);
    expect(start([apexBeta], beta: true).read(themeRefusalProvider('apex')), isNull);
    expect(start([apexWithdrawn], beta: true).read(themeRefusalProvider('apex')), 'withdrawn');
  });

  group('a theme for a newer OpenDash', () {
    const apexNewer = {'id': 'apex', 'name': 'Apex', 'minOpenDash': 40001, 'message': 'Apex needs a newer OpenDash.'};
    tearDown(() => BuildInfo.number = null);

    test('is refused on an older build, even to the rider on it, and taken off', () {
      BuildInfo.number = 40000;
      final c = start([apexNewer], beta: true);
      expect(c.read(themeStatesProvider)['apex'],
          const ThemeState(forNewer: true, message: 'Apex needs a newer OpenDash.'));
      expect(c.read(themeStatesProvider)['apex']!.takenOff, isTrue);
      expect(c.read(themeRefusalProvider('apex')), 'build');
      expect(selectable(c), ['classic']);
      final kept = start([apexNewer], kept: 'apex');
      expect(kept.read(themeRefusalProvider('apex')), 'build');
      expect(selectable(kept), ['classic']);
    });

    test('is offered from that build on', () {
      BuildInfo.number = 40001;
      final c = start([apexNewer]);
      expect(c.read(themeStatesProvider)['apex']!.takenOff, isFalse);
      expect(c.read(themeRefusalProvider('apex')), isNull);
      expect(selectable(c), ['classic', 'apex']);
    });

    test('is not judged while the build is not known', () {
      BuildInfo.number = null;
      final c = start([apexNewer]);
      expect(c.read(themeStatesProvider)['apex']!.forNewer, isFalse);
      expect(selectable(c), ['classic', 'apex']);
    });

    test('never Classic', () {
      BuildInfo.number = 40000;
      expect(selectable(start([{'id': 'classic', 'name': 'Classic', 'minOpenDash': 99999}])), contains('classic'));
    });
  });

  test("the states follow the catalogue in use: the bundled copy's until a fetched one is kept", () {
    final c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(MockPlatformService()),
      // No key: nothing is fetched, so the bundled copy stays.
      catalogPublicKeyProvider.overrideWithValue(''),
      bundledCatalogProvider.overrideWithValue(jsonEncode({
        ...jsonDecode(CatalogStore.bundledJson) as Map<String, Object?>,
        'themes': [
          {'id': 'classic', 'name': 'Classic'},
          apexBeta,
          {'id': 'neon', 'name': 'Neon', 'minOpenDash': 50000},
        ],
      })),
    ]);
    addTearDown(c.dispose);
    final states = c.read(themeStatesProvider);
    expect({for (final id in underTest) id: states[id]}, {'classic': const ThemeState(), 'apex': const ThemeState(channel: 'beta')});
    expect(states.keys, isNot(contains('neon')));
  });
}
