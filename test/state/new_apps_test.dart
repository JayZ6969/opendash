import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/new_apps_state.dart';
import 'package:opendash/state/ota_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Catalog extends CatalogNotifier {
  _Catalog(this.apps);
  final List<CatalogApp> apps;
  @override
  List<CatalogApp> build() => apps;
  void put(List<CatalogApp> next) => state = next;
}

CatalogApp _app(String id, {bool hidden = false}) =>
    CatalogApp.fromJson({...appCatalog.firstWhere((a) => a.id == id).toJson(), 'hidden': hidden});

void main() {
  tearDown(PrefsService.resetForTest);

  late MockPlatformService platform;
  late _Catalog catalog;

  Future<ProviderContainer> start(List<CatalogApp> apps, {Map<String, Object> prefs = const {}, bool beta = false}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await PrefsService.init();
    platform = MockPlatformService();
    catalog = _Catalog(apps);
    final c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(platform),
      catalogProvider.overrideWith(() => catalog),
      betaChannelProvider.overrideWithValue(beta),
    ]);
    addTearDown(c.dispose);
    c.listen(newAppsProvider, (_, _) {});
    return c;
  }

  test('first run flags nothing', () async {
    final c = await start([_app('maps'), _app('weather')]);
    expect(c.read(newAppsProvider), isEmpty);
    expect(PrefsService.getString(PrefsKeys.appsSeen, '').split(','), unorderedEquals(['maps', 'weather']));
  });

  test('an added app is new until seen', () async {
    final c = await start([_app('maps')], prefs: {PrefsKeys.appsSeen: 'maps'});
    expect(c.read(newAppsProvider), isEmpty);
    catalog.put([_app('maps'), _app('weather')]);
    expect(c.read(newAppsProvider), {'weather'});
    c.read(newAppsProvider.notifier).seen(['weather']);
    expect(c.read(newAppsProvider), isEmpty);
    expect(PrefsService.getString(PrefsKeys.appsSeen, '').split(','), unorderedEquals(['maps', 'weather']));
  });

  for (final (beta, expected) in [(false, <String>{}), (true, {'weather'})]) {
    test('a beta app is new ${beta ? 'to' : 'not to'} a ${beta ? 'beta' : 'stable'} rider', () async {
      final b = CatalogApp.fromJson({..._app('weather').toJson(), 'channel': 'beta', 'minOpenDash': 0});
      final c = await start([_app('maps')], prefs: {PrefsKeys.appsSeen: 'maps'}, beta: beta);
      catalog.put([_app('maps'), b]);
      expect(c.read(newAppsProvider), expected);
    });
  }

  test('un-hiding counts as new', () async {
    final c = await start([_app('maps'), _app('weather', hidden: true)]);
    expect(c.read(newAppsProvider), isEmpty);
    catalog.put([_app('maps'), _app('weather')]);
    expect(c.read(newAppsProvider), {'weather'});
  });

  test('installed apps are never new', () async {
    final c = await start([_app('maps')], prefs: {PrefsKeys.appsSeen: 'maps'});
    platform.setInstalled(_app('weather').package);
    catalog.put([_app('maps'), _app('weather')]);
    await c.read(appManagerProvider.notifier).refresh();
    expect(c.read(appManagerProvider)['weather']?.present, isTrue);
    expect(c.read(newAppsProvider), isEmpty);
  });

  // Going back from a bad version removes the app for a moment: it was the
  // rider's all along, not news.
  test('an app seen installed is not new once it is removed', () async {
    final c = await start([_app('maps'), _app('weather')], prefs: {PrefsKeys.appsSeen: 'maps'});
    platform.setInstalled(_app('weather').package);
    await c.read(appManagerProvider.notifier).refresh();
    platform.setInstalled(_app('weather').package, installed: false);
    await c.read(appManagerProvider.notifier).refresh();
    expect(c.read(appManagerProvider)['weather'], AppStatus.notInstalled);
    expect(c.read(newAppsProvider), isEmpty);
    expect(PrefsService.getString(PrefsKeys.appsSeen, '').split(','), unorderedEquals(['maps', 'weather']));
  });

  test('before anything was recorded, an installed app does not start the record', () async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
    final platform = MockPlatformService()..setInstalled(_app('weather').package);
    final c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(platform),
      catalogProvider.overrideWith(() => _Catalog([_app('maps'), _app('weather')])),
    ]);
    addTearDown(c.dispose);
    await c.read(appManagerProvider.notifier).refresh();
    expect(PrefsService.has(PrefsKeys.appsSeen), isFalse, reason: 'the first run records everything on offer itself');
  });
}
