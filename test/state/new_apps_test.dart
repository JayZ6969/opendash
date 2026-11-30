import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/new_apps_state.dart';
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

  Future<ProviderContainer> start(List<CatalogApp> apps, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await PrefsService.init();
    platform = MockPlatformService();
    catalog = _Catalog(apps);
    final c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(platform),
      catalogProvider.overrideWith(() => catalog),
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
}
