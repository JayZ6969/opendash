import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/screen_state.dart';
import 'package:opendash/state/toast_state.dart';

/// A release found bad in testing (`skipVersions`, `maxVersion` in the
/// catalogue): never offered, and a rider already on it is taken back to
/// the release that is, through Android's uninstall dialog and the normal
/// install.
void main() {
  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  final bundled = [for (final a in appCatalog) if (!a.systemApp) a];
  tearDown(() => CatalogStore.set(bundled));

  /// The bundled catalogue with [holds] on the browser's entry.
  String holding(Map<String, Object?> holds) {
    final doc = jsonDecode(CatalogStore.bundledJson) as Map<String, Object?>;
    return jsonEncode({
      ...doc,
      'apps': [
        for (final e in (doc['apps']! as List).cast<Map<String, Object?>>()) e['id'] == 'browser' ? {...e, ...holds} : e,
      ],
    });
  }

  final pkg = appCatalog.firstWhere((a) => a.id == 'browser').package;
  Release r(String v) => Release(version: v, title: v, prerelease: false, asset: 'duckduckgo-$v-play-release.apk');

  void apps(
    String installedVersion,
    Map<String, Object?> holds,
    List<String> releases,
    void Function(FakeAsync async, ProviderContainer c, MockPlatformService platform, CatalogApp browser) body, {
    void Function(MockPlatformService platform)? before,
    MockPlatformService? using,
  }) {
    fakeAsync((async) {
      final browser = appCatalog.firstWhere((a) => a.id == 'browser');
      final platform = (using ?? MockPlatformService())
        ..setInstalled(pkg)
        ..installedInfos[pkg] = ApkInfo(package: pkg, versionCode: 1, versionName: installedVersion, signer: browser.signer);
      platform.releaseLists[browser.releaseUrl] = [for (final v in releases) r(v)];
      before?.call(platform);
      final c = ProviderContainer(overrides: [
        platformServiceProvider.overrideWithValue(platform),
        catalogPublicKeyProvider.overrideWithValue(''),
        bundledCatalogProvider.overrideWithValue(holding(holds)),
      ]);
      for (final p in [sessionProvider, toastProvider, appManagerProvider, mockAppProvider]) {
        c.listen(p, (_, _) {});
      }
      c.read(vehicleProvider.notifier)
        ..setConnected(true)
        ..setLocked(false)
        ..setVehicleState(VehicleState.parked)
        ..setWifi(true);
      c.read(catalogProvider);
      async.elapse(const Duration(milliseconds: 100));
      body(async, c, platform, appCatalog.firstWhere((a) => a.id == 'browser'));
      c.dispose();
    });
  }

  void refresh(FakeAsync async, ProviderContainer c) {
    c.read(appManagerProvider.notifier).refresh();
    async.elapse(const Duration(seconds: 1));
  }

  List<Map<Object?, Object?>> steps() =>
      [for (final e in AnalyticsLogger.instance.recent('apps', 'rollback')) e['data']! as Map];

  const skip306 = {'skipVersions': ['5.306.0']};
  const back = ['5.306.0', '5.305.0'];

  group('a bad version installed', () {
    test('is found, with the release to go back to; no update is offered', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), '5.305.0');
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
        expect(apps.newerVersion('browser'), isNull);
        expect(platform.downloads, 0);
      });
    });

    test('above maxVersion: what is offered is at most it, and is not an update', () {
      apps('5.306.0', {'maxVersion': '5.305.0'}, ['5.307.0', '5.306.0', '5.305.0'], (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), '5.305.0');
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed, reason: '5.307.0 is held too');
      });
    });

    test('a pre-release of a skipped version is not the skipped version', () {
      apps('5.306.0-beta1', skip306, ['5.305.0'], (async, c, platform, browser) {
        refresh(async, c);
        expect(c.read(appManagerProvider.notifier).heldVersion('browser'), isNull);
      });
    });

    test('with nothing offered there is nowhere to go back to', () {
      apps('5.306.0', skip306, ['5.306.0'], (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), isNull);
      });
    });

    // Going forward keeps the rider's data; Android allows it as an update.
    test('a fixed release newer than it is an ordinary update, not a way back', () {
      apps('5.306.0', skip306, ['5.307.0', '5.306.0'], (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), isNull);
        expect(c.read(appManagerProvider)['browser'], AppStatus.updateAvailable);
        expect(apps.newerVersion('browser'), '5.307.0');
      });
    });

    test('a version that is not held is left alone', () {
      apps('5.305.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), isNull);
        expect(apps.rollbackVersion('browser'), isNull);
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
      });
    });
  });

  group('the installed tag', () {
    // Android Auto's `4.10-beta2` installs as 4.1.0-beta2: the tag it came
    // from is what skipVersions names.
    test('a skipped tag holds the version it installed as', () {
      PrefsService.setString('${PrefsKeys.appInstalledTag}.browser', '4.10-beta2');
      apps('4.1.0-beta2', {'skipVersions': ['4.10-beta2']}, ['4.10-beta2', '4.0.0'], (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), '4.1.0-beta2');
        expect(apps.rollbackVersion('browser'), '4.0.0');
      });
    });

    test('a name that is held, installed from the offered tag, is the good one after all', () {
      PrefsService.setString('${PrefsKeys.appInstalledTag}.browser', '5.307.0');
      apps('5.306.0', skip306, ['5.307.0', '5.306.0'], (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.heldVersion('browser'), isNull);
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed, reason: 'not an update to itself');
        refresh(async, c);
        expect(apps.heldVersion('browser'), isNull, reason: 'not found bad again at the next refresh');
      });
    });
  });

  group('asking GitHub', () {
    int asked(MockPlatformService platform, CatalogApp browser) => platform.releasesAsked.where((u) => u == browser.releaseUrl).length;

    test('an answer with nothing offered is a fixed version not out yet, and is not asked again within half an hour', () {
      apps('5.306.0', skip306, ['5.306.0'], (async, c, platform, browser) {
        refresh(async, c);
        expect(c.read(appManagerProvider.notifier).noFixYet('browser'), isTrue);
        final n = asked(platform, browser);
        refresh(async, c);
        refresh(async, c);
        expect(asked(platform, browser), n);
      });
    });

    test('no answer is not "no fix": nothing is claimed, and it is asked again after five minutes, not at every refresh', () {
      apps(before: (p) => p.releasesUnreachable = true, '5.306.0', skip306, back, (async, c, platform, browser) {
        AnalyticsLogger.instance.monoOverride = () => async.elapsed.inMicroseconds;
        addTearDown(() => AnalyticsLogger.instance.monoOverride = null);
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        expect(apps.noFixYet('browser'), isFalse);
        expect(apps.rollbackVersion('browser'), isNull);
        final n = asked(platform, browser);
        refresh(async, c);
        expect(asked(platform, browser), n);
        platform.releasesUnreachable = false;
        async.elapse(AppManagerNotifier.retryCheckAfter);
        refresh(async, c);
        expect(apps.rollbackVersion('browser'), '5.305.0');
      });
    });

    test('refreshes in a row look up once', () {
      apps('5.306.0', skip306, ['5.306.0'], (async, c, platform, browser) {
        final before = asked(platform, browser);
        final apps = c.read(appManagerProvider.notifier);
        apps.refresh();
        apps.refresh();
        apps.refresh();
        async.elapse(const Duration(seconds: 1));
        expect(asked(platform, browser) - before, lessThanOrEqualTo(2), reason: 'one look back and one update check, not one per refresh');
      });
    });
  });

  group('going back', () {
    test('downloads and checks first, then uninstalls, then installs that file; the remembered entry stays', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        final entry = PrefsService.getString('${PrefsKeys.appEntry}.browser', '');
        expect(entry, jsonEncode(browser.toJson()));
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(const Duration(milliseconds: 100));
        expect(platform.uninstallRequests, isEmpty, reason: 'not before the way back is in hand');
        async.elapse(const Duration(seconds: 1));
        expect(platform.downloadedVersions, ['5.305.0']);
        expect(platform.uninstallRequests, [pkg]);
        expect(apps.rollbackPending('browser'), isTrue);
        async.elapse(const Duration(milliseconds: 400));
        apps.onResume();
        async.elapse(const Duration(seconds: 5));
        expect(platform.isInstalled(pkg), isFalse);
        expect(platform.downloads, 1, reason: 'the file fetched before is installed');
        expect(platform.installs, 1);
        expect(PrefsService.getString('${PrefsKeys.appEntry}.browser', ''), entry);
        expect(steps().map((s) => s['step']), ['offered', 'confirmed', 'downloaded', 'uninstall_opened', 'removed']);
        expect(steps()[1], {'id': 'browser', 'from': '5.306.0', 'to': '5.305.0', 'step': 'confirmed'});
        platform.setInstalled(pkg);
        refresh(async, c);
        expect(apps.rollbackPending('browser'), isFalse, reason: 'installed again: nothing owed');
      });
    });

    test('a download that fails or is refused leaves the app installed and untouched', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.signerOverride = 'f' * 64;
        c.read(appManagerProvider.notifier).rollback(browser);
        async.elapse(const Duration(seconds: 5));
        expect(platform.uninstallRequests, isEmpty);
        expect(platform.isInstalled(pkg), isTrue);
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
        expect(steps().last['step'], 'download_failed');
      });
    });

    test('a removal slower than the rider: installed when it lands', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.uninstallTakes = const Duration(seconds: 20);
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(const Duration(seconds: 2));
        apps.onResume();
        async.elapse(const Duration(seconds: 25));
        expect(platform.installs, 1);
        expect(steps().last['step'], 'removed');
      });
    });

    test('the dialog cancelled: the app stays, nothing is installed, and a later removal elsewhere starts nothing', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.uninstallConfirms = false;
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(const Duration(seconds: 2));
        apps.onResume();
        async.elapse(AppManagerNotifier.uninstallWaitFor + const Duration(seconds: 5));
        expect(platform.installs, 0);
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), '5.305.0', reason: 'the tile stays as it was');
        expect(apps.rollbackPending('browser'), isFalse);
        expect(steps().last['step'], 'cancelled');
        platform.setInstalled(pkg, installed: false);
        async.elapse(const Duration(minutes: 3));
        expect(platform.installs, 0);
      });
    });

    test('tapped again after a cancel: the kept file is used, not fetched again', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.uninstallConfirms = false;
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(AppManagerNotifier.uninstallWaitFor + const Duration(seconds: 5));
        platform.uninstallConfirms = true;
        apps.rollback(browser);
        async.elapse(const Duration(seconds: 1));
        apps.onResume();
        async.elapse(const Duration(seconds: 5));
        expect(platform.downloads, 1);
        expect(platform.installs, 1);
      });
    });

    // Android read the app as gone when it was not, and its installer then
    // refused the older release: the way back is offered again at once, and
    // the file is not kept for anything else.
    test('an install after "removed" that fails: Go back returns at the next refresh, with a fresh download', () {
      final platform = _Misread();
      apps(using: platform, '5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.uninstallConfirms = false;
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(const Duration(milliseconds: 1200));
        expect(platform.uninstallRequests, [pkg]);
        apps.onResume();
        async.elapse(const Duration(milliseconds: 100));
        (platform as _Misread).misreads = 1;
        async.elapse(const Duration(seconds: 3));
        expect(steps().last['step'], 'removed');
        expect(platform.installs, 1);
        refresh(async, c);
        expect(apps.heldVersion('browser'), '5.306.0');
        expect(apps.rollbackVersion('browser'), '5.305.0');
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
        apps.rollback(browser);
        async.elapse(const Duration(seconds: 2));
        expect(platform.downloads, 2, reason: 'the refused file is not used again');
      });
    });

    test('a dialog that never answers is given up on', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        platform.uninstallHangs = true;
        c.read(appManagerProvider.notifier).rollback(browser);
        async.elapse(AppManagerNotifier.uninstallWaitFor - const Duration(seconds: 5));
        expect(steps().last['step'], 'uninstall_opened', reason: 'still waiting');
        async.elapse(const Duration(seconds: 10));
        expect(steps().last['step'], 'timeout');
        platform.setInstalled(pkg, installed: false);
        async.elapse(const Duration(minutes: 1));
        expect(platform.installs, 0);
      });
    });

    test('not on the move', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        c.read(vehicleProvider.notifier)
          ..setVehicleState(VehicleState.riding)
          ..setSpeed(20);
        async.elapse(const Duration(milliseconds: 100));
        c.read(appManagerProvider.notifier).rollback(browser);
        async.elapse(const Duration(seconds: 5));
        expect(platform.uninstallRequests, isEmpty);
        expect(platform.downloads, 0);
        expect(steps().map((s) => s['step']), ['offered'], reason: 'refused before anything is confirmed');
      });
    });

    test('ridden off during the download: no uninstall dialog on the move', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        c.read(appManagerProvider.notifier).rollback(browser);
        async.elapse(const Duration(milliseconds: 300));
        c.read(vehicleProvider.notifier)
          ..setVehicleState(VehicleState.riding)
          ..setSpeed(20);
        async.elapse(const Duration(seconds: 5));
        expect(platform.downloads, 1);
        expect(platform.uninstallRequests, isEmpty);
        expect(c.read(appManagerProvider)['browser'], AppStatus.installed);
      });
    });

    test('nothing to go back to: nothing happens', () {
      apps('5.306.0', skip306, ['5.306.0'], (async, c, platform, browser) {
        refresh(async, c);
        c.read(appManagerProvider.notifier).rollback(browser);
        async.elapse(const Duration(seconds: 5));
        expect(platform.uninstallRequests, isEmpty);
        expect(platform.downloads, 0);
      });
    });

    test('removed, then the scooter rides off: the file waits as "ready to install" for a stop', () {
      apps('5.306.0', skip306, back, (async, c, platform, browser) {
        refresh(async, c);
        final apps = c.read(appManagerProvider.notifier);
        apps.rollback(browser);
        async.elapse(const Duration(milliseconds: 1500));
        apps.onResume();
        c.read(vehicleProvider.notifier)
          ..setVehicleState(VehicleState.riding)
          ..setSpeed(20);
        async.elapse(const Duration(seconds: 5));
        expect(platform.downloadedVersions, ['5.305.0']);
        expect(platform.installs, 0);
        expect(c.read(appManagerProvider)['browser'], AppStatus.ready);
      });
    });
  });
}

/// Reads the app as gone [misreads] times while it is there, and has the
/// installer refuse what it is given.
class _Misread extends MockPlatformService {
  int misreads = 0;

  @override
  bool isInstalled(String packageName) {
    if (misreads > 0 && super.isInstalled(packageName)) {
      misreads--;
      return false;
    }
    return super.isInstalled(packageName);
  }

  @override
  Future<bool> installApk(String filePath) async {
    installs++;
    return false;
  }
}
