import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The catalogue fetched from GitHub Pages, against files in
/// `test/fixtures/catalog/` signed with the throwaway key beside them.
void main() {
  const dir = 'test/fixtures/catalog';
  String fx(String name) => File('$dir/$name').readAsStringSync();
  final key = fx('test_key.pub.b64').trim();
  const sigUrl = '$kCatalogUrl.sig';
  final bundled = parseCatalog(CatalogStore.bundledJson)!;
  final bundledIds = [
    ...bundled.apps.map((a) => a['id']),
    CatalogApp.androidSettingsId,
    CatalogApp.stockDashboardId,
  ];

  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(() {
    PrefsService.resetForTest();
    CatalogStore.set(mergeCatalog(bundled, bundled));
  });

  List<Map<String, Object?>> log(String evt) => [
    for (final e in AnalyticsLogger.instance.recent('catalog', evt))
      (e['data'] as Map).cast<String, Object?>(),
  ];
  List<String> ids() => [for (final a in appCatalog) a.id];

  void serve(MockPlatformService p, String name, {String? sig}) {
    p.fetchAnswers[kCatalogUrl] = (status: 200, etag: '"$name"', body: fx('$name.json'));
    p.fetchAnswers[sigUrl] = (status: 200, etag: null, body: fx('${sig ?? name}.json.sig'));
  }

  void cache(String name) {
    PrefsService.setString(PrefsKeys.catalogJson, fx('$name.json'));
    PrefsService.setString(PrefsKeys.catalogSig, fx('$name.json.sig'));
  }

  void run(
    void Function(FakeAsync async, ProviderContainer c, MockPlatformService p) body, {
    void Function(MockPlatformService p)? before,
    String? publicKey,
    String? bundledJson,
  }) {
    fakeAsync((async) {
      final p = MockPlatformService();
      before?.call(p);
      final c = ProviderContainer(
        overrides: [
          platformServiceProvider.overrideWithValue(p),
          catalogPublicKeyProvider.overrideWithValue(publicKey ?? key),
          if (bundledJson != null) bundledCatalogProvider.overrideWithValue(bundledJson),
        ],
      );
      c.listen(catalogProvider, (_, _) {});
      async.flushMicrotasks();
      body(async, c, p);
      async.flushMicrotasks();
      c.dispose();
    });
  }

  test('starts from the bundled copy with no cache', () {
    run((async, c, p) {
      expect(ids(), bundledIds);
      expect([for (final a in c.read(catalogProvider)) a.id], bundledIds);
    });
  });

  test('a valid cached copy is used at start', () {
    cache('v2');
    run((async, c, p) {
      expect(ids(), contains('zzz'));
      expect(ids(), isNot(contains('newpipe')));
    });
  });

  test('valid newer copy replaces it', () {
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(p.fetched, [kCatalogUrl, sigUrl]);
      expect(ids(), contains('zzz'));
      expect(ids(), isNot(contains('newpipe')));
      expect(ids().sublist(ids().length - 2), [CatalogApp.androidSettingsId, CatalogApp.stockDashboardId]);
      expect(c.read(catalogProvider), same(appCatalog));
      expect(PrefsService.getString(PrefsKeys.catalogJson, ''), fx('v2.json'));
      expect(PrefsService.getString(PrefsKeys.catalogSig, ''), fx('v2.json.sig'));
      expect(PrefsService.getString(PrefsKeys.catalogEtag, ''), '"v2"');
      expect(log('loaded').single, {'issued': 2});
    });
  });

  test('an entry that did not change stays the same object', () {
    run((async, c, p) {
      final maps = appCatalog.singleWhere((a) => a.id == 'maps');
      serve(p, 'v2');
      c.read(catalogProvider.notifier).refresh();
      async.flushMicrotasks();
      expect(ids(), contains('zzz'));
      expect(appCatalog.singleWhere((a) => a.id == 'maps'), same(maps));
    });
  });

  test('captive portal page is rejected', () {
    run(
      before: (p) {
        p.fetchAnswers[kCatalogUrl] = (status: 200, etag: null, body: '<html><body>Log in to Wi-Fi</body></html>');
        p.fetchAnswers[sigUrl] = (status: 200, etag: null, body: '<html></html>');
      },
      (async, c, p) {
        expect(ids(), bundledIds);
        expect(log('rejected').single, containsPair('reason', 'parse'));
        expect(PrefsService.has(PrefsKeys.catalogJson), isFalse);
      },
    );
  });

  test('mismatched signature is rejected', () {
    run(before: (p) => serve(p, 'v2', sig: 'v3'), (async, c, p) {
      expect(ids(), bundledIds);
      expect(log('rejected').single, containsPair('reason', 'signature'));
      expect(PrefsService.has(PrefsKeys.catalogJson), isFalse);
    });
  });

  test('older copy is rejected', () {
    cache('v3');
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(ids(), isNot(contains('zzz')));
      expect(log('rejected').single, {'issued': 2, 'reason': 'older'});
      expect(PrefsService.getString(PrefsKeys.catalogJson, ''), fx('v3.json'));
      expect(PrefsService.getString(PrefsKeys.catalogSig, ''), fx('v3.json.sig'));
    });
  });

  // v2's apps (zzz, no newpipe) as a build that carries issued 5.
  String bundled5() => jsonEncode({...jsonDecode(fx('v2.json')) as Map<String, Object?>, 'issued': 5});

  test('a tampered cache is not used', () {
    cache('v2');
    PrefsService.setString(PrefsKeys.catalogSig, fx('v3.json.sig'));
    run((async, c, p) {
      expect(ids(), bundledIds);
    });
  });

  // A new key in a new build: the file on Pages is the same bytes, only its
  // signature changed, so asking with the old ETag would get a 304.
  test('a kept copy that no longer verifies is fetched again in full', () {
    cache('v2');
    PrefsService.setString(PrefsKeys.catalogSig, fx('v3.json.sig'));
    PrefsService.setString(PrefsKeys.catalogEtag, '"v2"');
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(p.fetched, [kCatalogUrl, sigUrl]);
      expect(log('unchanged'), isEmpty);
      expect(log('loaded').single, {'issued': 2});
      expect(ids(), contains('zzz'));
      expect(PrefsService.getString(PrefsKeys.catalogSig, ''), fx('v2.json.sig'));
    });
  });

  test('newer bundled copy beats older cache', () {
    cache('v3');
    run(bundledJson: bundled5(), (async, c, p) {
      expect(ids(), contains('zzz'));
      expect(ids(), isNot(contains('newpipe')), reason: 'the signed cache, issued 3, is older');
    });
  });

  test('a cache that does not parse is not used', () {
    cache('v0');
    run((async, c, p) {
      expect(ids(), bundledIds);
    });
  });

  test('fetched copy older than bundled is rejected', () {
    run(bundledJson: bundled5(), before: (p) => serve(p, 'v4'), (async, c, p) {
      expect(log('rejected').single, {'issued': 4, 'reason': 'older'});
      expect(ids(), isNot(contains('newpipe')));
      expect(PrefsService.has(PrefsKeys.catalogJson), isFalse);
    });
  });

  test('304 keeps everything', () {
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      final before = appCatalog;
      c.read(catalogProvider.notifier).refresh();
      async.flushMicrotasks();
      expect(p.fetched, [kCatalogUrl, sigUrl, kCatalogUrl], reason: 'no signature fetched for a 304');
      expect(log('unchanged').single, {'issued': 2});
      expect(appCatalog, same(before));
      expect(PrefsService.getString(PrefsKeys.catalogJson, ''), fx('v2.json'));
    });
  });

  test('looks again every six hours', () {
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(p.fetched, [kCatalogUrl, sigUrl]);
      async.elapse(CatalogNotifier.refreshEvery - const Duration(minutes: 1));
      expect(p.fetched, hasLength(2));
      async.elapse(const Duration(minutes: 2));
      expect(p.fetched, hasLength(3));
    });
  });

  // A revocation should reach a dashboard that missed one look well before
  // the next six-hourly one.
  test('a look that gets no answer is tried once more after fifteen minutes, and no more', () {
    run((async, c, p) {
      expect(p.fetched, [kCatalogUrl]);
      async.elapse(CatalogNotifier.retryAfter - const Duration(minutes: 1));
      expect(p.fetched, hasLength(1));
      async.elapse(const Duration(minutes: 2));
      expect(p.fetched, hasLength(2), reason: 'the retry');
      async.elapse(CatalogNotifier.refreshEvery - CatalogNotifier.retryAfter - const Duration(minutes: 2));
      expect(p.fetched, hasLength(2), reason: 'a failed retry waits for the next look');
      expect([for (final e in log('rejected')) e['reason']], ['unreachable', 'unreachable']);
    });
  });

  test('a signature from another copy of the file is tried again, and the right one taken', () {
    run(before: (p) => serve(p, 'v2', sig: 'v3'), (async, c, p) {
      expect(log('rejected').single, containsPair('reason', 'signature'));
      serve(p, 'v2');
      async.elapse(CatalogNotifier.retryAfter + const Duration(seconds: 1));
      expect(log('loaded').single, {'issued': 2});
      expect(ids(), contains('zzz'));
    });
  });

  test('a Wi-Fi login page in its place is tried again', () {
    run(
      before: (p) {
        p.fetchAnswers[kCatalogUrl] = (status: 200, etag: null, body: '<html>Log in to Wi-Fi</html>');
        p.fetchAnswers[sigUrl] = (status: 200, etag: null, body: '<html></html>');
      },
      (async, c, p) {
        serve(p, 'v2');
        async.elapse(CatalogNotifier.retryAfter + const Duration(seconds: 1));
        expect(log('loaded').single, {'issued': 2});
      },
    );
  });

  test('an older copy is an answer: not tried again before the next look', () {
    cache('v3');
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(log('rejected').single, containsPair('reason', 'older'));
      async.elapse(const Duration(hours: 1));
      expect(p.fetched, hasLength(2));
    });
  });

  test('joining Wi-Fi looks again once the link settles, once for a link that drops and comes back', () {
    run(before: (p) => serve(p, 'v2'), (async, c, p) {
      final v = c.read(vehicleProvider.notifier);
      expect(p.fetched, hasLength(2));
      v.setWifi(false);
      v.setWifi(true);
      async.elapse(CatalogNotifier.wifiSettle - const Duration(seconds: 1));
      v.setWifi(false);
      v.setWifi(true);
      async.elapse(CatalogNotifier.wifiSettle - const Duration(seconds: 1));
      expect(p.fetched, hasLength(2), reason: 'the link is still settling');
      async.elapse(const Duration(seconds: 2));
      expect(p.fetched, hasLength(3));
      expect(log('unchanged').single, {'issued': 2});
    });
  });

  test('required ids can be hidden, not deleted', () {
    run(before: (p) => serve(p, 'no_shield'), (async, c, p) {
      final shield = appCatalog.singleWhere((a) => a.id == 'ota-shield');
      expect(shield.hidden, isTrue);
      expect(appCatalog.where((a) => a.id != 'ota-shield').every((a) => !a.hidden), isTrue);
    });
  });

  test('an app a rider has stays when the catalogue drops it, hidden; the catalogue wins where it has the app', () {
    final weather = appCatalog.singleWhere((a) => a.id == 'weather');
    final browser = appCatalog.singleWhere((a) => a.id == 'browser');
    final oldBrowser = {...browser.toJson(), 'description': 'an old description'};
    run(
      before: (p) {
        PrefsService.setString('${PrefsKeys.appEntry}.weather', jsonEncode(weather.toJson()));
        PrefsService.setString('${PrefsKeys.appEntry}.browser', jsonEncode(oldBrowser));
        PrefsService.setString('${PrefsKeys.appEntry}.broken', '{"id": "broken"}');
        serve(p, 'no_weather');
      },
      (async, c, p) {
        expect(log('loaded').single, {'issued': 5});
        final kept = appCatalog.singleWhere((a) => a.id == 'weather');
        expect(kept.hidden, isTrue);
        expect(kept.package, weather.package);
        expect(appCatalog.singleWhere((a) => a.id == 'browser').description, browser.description);
        expect(ids(), isNot(contains('broken')));
      },
    );
  });

  test('mergeCatalog appends what it is given to remember after the catalogue, hidden', () {
    final doc = parseCatalog(fx('no_weather.json'))!;
    final weather = appCatalog.singleWhere((a) => a.id == 'weather');
    final browser = appCatalog.singleWhere((a) => a.id == 'browser');
    final merged = mergeCatalog(doc, bundled, remembered: [weather, CatalogApp.fromJson({...browser.toJson(), 'name': 'Old'})]);
    expect(merged.last.id, 'weather');
    expect(merged.last.hidden, isTrue);
    expect(merged.where((a) => a.id == 'browser').single.name, browser.name);
  });

  test('system apps and unreadable entries in a fetched copy are dropped', () {
    run(before: (p) => serve(p, 'odd'), (async, c, p) {
      expect(log('loaded').single, {'issued': 2});
      expect(ids(), bundledIds);
      expect(appCatalog.singleWhere((a) => a.id == CatalogApp.androidSettingsId), same(androidSettingsApp));
    });
  });

  test('an entry that would fail later, at a download, is dropped while the catalogue is read', () {
    final weather = appCatalog.singleWhere((a) => a.id == 'weather').toJson();
    final doc = CatalogDoc(schema: 1, issued: 2, apps: [
      {...weather, 'id': 'bad-abi', 'package': 'p.abi', 'abiAssets': {'arm64-v8a': 7}},
      {...weather, 'id': 'bad-title', 'package': 'p.title', 'releaseTitle': '(v'},
      weather,
    ]);
    final merged = [for (final a in mergeCatalog(doc, bundled)) a.id];
    expect(merged, isNot(contains('bad-abi')));
    expect(merged, isNot(contains('bad-title')));
    expect(merged, contains('weather'));
    expect([for (final e in log('dropped')) e['id']], ['bad-abi', 'bad-title']);
  });

  test('an entry on a channel this build does not know is dropped alone', () {
    final weather = appCatalog.singleWhere((a) => a.id == 'weather').toJson();
    final doc = CatalogDoc(schema: 1, issued: 2, apps: [
      {...weather, 'id': 'odd-channel', 'package': 'p.odd', 'channel': 'nightly'},
      {...weather, 'id': 'beta-app', 'package': 'p.beta', 'channel': 'beta'},
      weather,
    ]);
    final merged = [for (final a in mergeCatalog(doc, bundled)) a.id];
    expect(merged, isNot(contains('odd-channel')));
    expect(merged, containsAll(['beta-app', 'weather']));
    expect([for (final e in log('dropped')) e['id']], ['odd-channel']);
  });

  test('unreachable', () {
    run((async, c, p) {
      expect(ids(), bundledIds);
      expect(log('rejected').single, containsPair('reason', 'unreachable'));
      expect(PrefsService.has(PrefsKeys.catalogJson), isFalse);
      expect(PrefsService.has(PrefsKeys.catalogEtag), isFalse);
    });
  });

  test('no key: nothing is fetched', () {
    run(publicKey: '', before: (p) => serve(p, 'v2'), (async, c, p) {
      expect(p.fetched, isEmpty);
      expect(ids(), bundledIds);
      expect(log('rejected').single, containsPair('reason', 'no-key'));
    });
  });

  // Boot reads the kept copy before anything can verify it
  // (`ThemeWithdrawal.atBoot`): only bytes marked here, on a run that did.
  group('a copy that verifies is marked for the next boot', () {
    test('the kept copy, at start', () {
      cache('v2');
      run((async, c, p) {
        expect(PrefsService.getString(PrefsKeys.catalogVerified, ''), catalogDigest(fx('v2.json')));
      });
    });

    test('a fetched copy', () {
      run(before: (p) => serve(p, 'v2'), (async, c, p) {
        expect(PrefsService.getString(PrefsKeys.catalogVerified, ''), catalogDigest(fx('v2.json')));
      });
    });

    test('a kept copy that no longer verifies loses its mark', () {
      cache('v2');
      PrefsService.setString(PrefsKeys.catalogSig, fx('v3.json.sig'));
      PrefsService.setString(PrefsKeys.catalogVerified, catalogDigest(fx('v2.json')));
      run((async, c, p) {
        expect(PrefsService.has(PrefsKeys.catalogVerified), isFalse);
      });
    });

    test('the digest is of the exact bytes', () {
      expect(catalogDigest('{}'), isNot(catalogDigest('{} ')));
      expect(catalogDigest('{}'), catalogDigest('{}'));
    });
  });
}
