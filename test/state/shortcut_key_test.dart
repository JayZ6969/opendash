import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/themes/registry.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/shortcut_key.dart';
import 'package:shared_preferences/shared_preferences.dart';

CatalogApp app(String id) => appCatalog.firstWhere((a) => a.id == id);

void main() {
  setUp(AnalyticsLogger.instance.resetForTest);
  tearDown(PrefsService.resetForTest);

  Future<ProviderContainer> start({List<String> installed = const [], Map<String, Object> prefs = const {}, String theme = 'apex'}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await PrefsService.init();
    final platform = MockPlatformService();
    for (final id in installed) {
      platform.setInstalled(app(id).package);
    }
    final c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(platform),
      chosenSkinProvider.overrideWithValue(themeById(theme)),
    ]);
    addTearDown(c.dispose);
    c.listen(shortcutAppProvider, (_, _) {});
    await c.read(appManagerProvider.notifier).refresh();
    return c;
  }

  group('choices', () {
    test('the apps that make sense as one tap: the ride apps first, nothing behind the passcode or built in', () {
      expect([for (final a in shortcutChoices) a.id], ['android-auto', 'carplay', 'maps', 'brave', 'browser', 'newpipe', 'weather', 'localsend']);
      for (final a in shortcutChoices) {
        expect(a.passcode || a.systemApp || a.hiddenUnlessInstalled || a.comingSoon, isFalse, reason: a.id);
      }
    });
  });

  group('never chosen: the default follows what is installed', () {
    test('Maps installed: Maps', () async {
      final c = await start(installed: ['maps', 'carplay']);
      expect(c.read(shortcutAppProvider)?.id, 'maps');
    });

    test('only CarPlay installed: CarPlay', () async {
      final c = await start(installed: ['carplay', 'browser']);
      expect(c.read(shortcutAppProvider)?.id, 'carplay');
    });

    test('only Android Auto installed: Android Auto', () async {
      final c = await start(installed: ['android-auto']);
      expect(c.read(shortcutAppProvider)?.id, 'android-auto');
    });

    test('nothing installed: Maps, so the key offers to get it', () async {
      final c = await start();
      expect(c.read(shortcutAppProvider)?.id, 'maps');
    });

    test('nothing is stored for a default', () async {
      await start(installed: ['carplay']);
      expect(PrefsService.getString(PrefsKeys.shortcutKey, ''), '');
    });
  });

  group('chosen', () {
    test('a choice is stored, logged and read back on the next start', () async {
      final c = await start(installed: ['maps']);
      c.read(shortcutChoiceProvider.notifier).choose('browser');
      expect(c.read(shortcutAppProvider)?.id, 'browser');
      expect(PrefsService.getString(PrefsKeys.shortcutKey, ''), 'browser');
      expect(AnalyticsLogger.instance.recent('settings', 'change').last['data'], containsPair('key', 'shortcutKey'));
      final again = await start(installed: ['maps'], prefs: {PrefsKeys.shortcutKey: 'browser'});
      expect(again.read(shortcutAppProvider)?.id, 'browser');
    });

    test('an app that is not installed may be chosen', () async {
      final c = await start();
      c.read(shortcutChoiceProvider.notifier).choose('carplay');
      expect(c.read(shortcutAppProvider)?.id, 'carplay');
    });

    test('None: no key', () async {
      final c = await start(installed: ['maps']);
      c.read(shortcutChoiceProvider.notifier).choose(shortcutNone);
      expect(c.read(shortcutAppProvider), isNull);
      expect(PrefsService.getString(PrefsKeys.shortcutKey, ''), shortcutNone);
    });

    test('never chosen, Classic shows none; a choice shows on Classic too', () async {
      final c = await start(installed: ['maps'], theme: 'classic');
      expect(c.read(shortcutAppProvider), isNull);
      c.read(shortcutChoiceProvider.notifier).choose('maps');
      expect(c.read(shortcutAppProvider)?.id, 'maps');
    });

    test('a stored id no longer offered reads as the default', () async {
      final c = await start(installed: ['carplay'], prefs: {PrefsKeys.shortcutKey: 'terminal'});
      expect(c.read(shortcutAppProvider)?.id, 'carplay');
    });
  });
}
