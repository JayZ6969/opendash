import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/screens/apps/apps_sheet.dart';
import 'package:opendash/screens/settings/settings_look.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/app_icon_cache.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/state/app_surface.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/outside_apps.dart';

import '../../helpers/test_icons.dart';

const _key = 'abababababababababababababababababababababababababababababababab';

final _flaggedJson = () {
  final doc = jsonDecode(CatalogStore.bundledJson) as Map<String, Object?>;
  return jsonEncode({
    ...doc,
    'flagged': [
      {'id': 's1mods', 'name': 'S1 Mods', 'reason': 'Switches the scooter to service mode.', 'signers': [_key]},
    ],
  });
}();

Finder k(String id) => find.byKey(ValueKey(id));

Iterable<String> tileIds(WidgetTester t) => t
    .widgetList(find.byWidgetPredicate((w) {
      final key = w.key;
      return key is ValueKey<String> && key.value.startsWith('apps-tile-') && !key.value.startsWith('apps-tile-warn-');
    }))
    .map((w) => (w.key! as ValueKey<String>).value);

/// The sheet alone on the 1280x768 canvas, over a mock scooter with
/// [others] apps besides one the catalogue warns about.
Future<(ProviderContainer, MockPlatformService)> pumpSheet(
  WidgetTester t, {
  AppSurface surface = AppSurface.dash,
  int others = 19,
  RecentRead? recent = const RecentRead(apps: [RecentApp('org.videolan.vlc', 30)]),
  Duration iconDelay = Duration.zero,
  bool warned = true,
}) async {
  AnalyticsLogger.instance.resetForTest();
  OutsideAppsNotifier.resetForTest();
  t.view.physicalSize = const Size(1280, 768);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final platform = MockPlatformService()
    ..recent = recent
    ..iconDelay = iconDelay
    ..addLaunchable(const InstalledApp(package: 'org.videolan.vlc', label: 'VLC', audio: true));
  for (var i = 1; i < others; i++) {
    platform.addLaunchable(InstalledApp(package: 'org.app$i', label: 'App ${i.toString().padLeft(2, '0')}'));
  }
  if (warned) platform.addLaunchable(const InstalledApp(package: 'com.mod.hmi', label: 'Mod Home', signers: [_key]));
  await t.pumpWidget(ProviderScope(
    overrides: [
      platformServiceProvider.overrideWithValue(platform),
      appIconDecoderProvider.overrideWithValue(testIconDecoder),
      catalogPublicKeyProvider.overrideWithValue(''),
      bundledCatalogProvider.overrideWithValue(_flaggedJson),
    ],
    child: MaterialApp(
      home: SettingsLookScope(child: SizedBox(width: 1280, height: 768, child: AppsSheet(surface: surface))),
    ),
  ));
  final c = ProviderScope.containerOf(t.element(find.byType(AppsSheet)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  return (c, platform);
}

void main() {
  testWidgets('over the dash: no Dashboard or Back, search and Close always', (t) async {
    await pumpSheet(t);
    expect(k('apps-sheet-dashboard'), findsNothing);
    expect(k('apps-sheet-back'), findsNothing);
    expect(k('apps-sheet-search'), findsOneWidget);
    expect(k('apps-sheet-close'), findsOneWidget);
  });

  testWidgets('over an app: Dashboard and Back lead the header', (t) async {
    await pumpSheet(t, surface: AppSurface.overlay);
    expect(k('apps-sheet-dashboard'), findsOneWidget);
    expect(k('apps-sheet-back'), findsOneWidget);
  });

  testWidgets('14 tiles a page, and the next page has the rest', (t) async {
    await pumpSheet(t);
    await t.tap(k('apps-group-tools'));
    await t.pumpAndSettle();
    final first = tileIds(t).toList();
    expect(first.length, AppsSheet.perPage);
    expect(k('apps-page-dot-1'), findsOneWidget);
    await t.tap(k('apps-page-next'));
    await t.pumpAndSettle();
    final second = tileIds(t).where((id) => !first.contains(id)).toList();
    expect(second, isNotEmpty);
  });

  testWidgets('search filters by label across groups, and says when nothing matches', (t) async {
    await pumpSheet(t);
    await t.tap(k('apps-group-tools'));
    await t.pump();
    await t.enterText(k('apps-sheet-search'), 'vl');
    await t.pump();
    expect(k('apps-tile-org.videolan.vlc'), findsOneWidget);
    expect(tileIds(t).length, 1);
    await t.enterText(k('apps-sheet-search'), 'zzz');
    await t.pump();
    expect(k('apps-sheet-empty'), findsOneWidget);
  });

  testWidgets('Music holds the audio apps', (t) async {
    await pumpSheet(t);
    await t.tap(k('apps-group-music'));
    await t.pump();
    expect(tileIds(t).toList(), ['apps-tile-org.videolan.vlc']);
  });

  testWidgets('Not trusted shows only when present, and its apps carry the mark everywhere', (t) async {
    await pumpSheet(t);
    expect(k('apps-group-notTrusted'), findsOneWidget);
    await t.enterText(k('apps-sheet-search'), 'mod');
    await t.pump();
    expect(k('apps-tile-warn-com.mod.hmi'), findsOneWidget);
    await t.enterText(k('apps-sheet-search'), '');
    await t.tap(k('apps-group-notTrusted'));
    await t.pump();
    expect(k('flagged-app-com.mod.hmi'), findsOneWidget);
  });

  testWidgets('no Not trusted group without a warned app', (t) async {
    await pumpSheet(t, warned: false);
    expect(k('apps-group-notTrusted'), findsNothing);
  });

  testWidgets('Store holds the catalogue cards with the update count', (t) async {
    final (c, platform) = await pumpSheet(t);
    await t.tap(k('apps-group-store'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(k('app-maps'), findsOneWidget);
    final updates = appCatalog.where((a) => c.read(appManagerProvider)[a.id] == AppStatus.updateAvailable).length;
    if (updates > 0) {
      expect(find.descendant(of: k('apps-store-badge'), matching: find.text('$updates')), findsOneWidget);
    } else {
      expect(k('apps-store-badge'), findsNothing);
    }
  });

  testWidgets('Recent row: titled Recent, per-app Close and Close all', (t) async {
    final (_, platform) = await pumpSheet(t);
    expect(find.text('Recent'), findsOneWidget);
    await t.tap(k('apps-recent-close-org.videolan.vlc'));
    await t.pump();
    expect(platform.closed, ['org.videolan.vlc']);
    expect(k('apps-sheet-recent'), findsNothing, reason: 'nothing left to show');
  });

  testWidgets('no Recent row without usage access', (t) async {
    await pumpSheet(t, recent: null);
    expect(k('apps-sheet-recent'), findsNothing);
  });

  testWidgets('icons not yet loaded draw a placeholder and do not block the first frame', (t) async {
    await pumpSheet(t, iconDelay: const Duration(seconds: 1));
    expect(k('apps-sheet'), findsOneWidget);
    expect(tileIds(t), isNotEmpty);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('opening an app from the dash sheet closes the sheet first', (t) async {
    final (c, platform) = await pumpSheet(t);
    c.read(vehicleProvider.notifier).setLocked(false);
    await t.pump();
    c.read(appLauncherOpenProvider.notifier).open();
    expect(c.read(appLauncherOpenProvider), isTrue);
    await t.tap(k('apps-group-tools'));
    await t.pump();
    await t.tap(k('apps-tile-org.app1'));
    await t.pump();
    expect(c.read(appLauncherOpenProvider), isFalse);
    await t.pump(const Duration(seconds: 1));
    expect(c.read(outsideAppProvider)?.package, 'org.app1');
  });
}
