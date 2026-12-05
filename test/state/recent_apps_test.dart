import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/state/recent_apps.dart';

List<Map<Object?, Object?>> _logged(String cat, String evt) => [
  for (final e in AnalyticsLogger.instance.recent(cat, evt)) e['data']! as Map,
];

void main() {
  setUp(AnalyticsLogger.instance.resetForTest);

  String pkg(String id) => appCatalog.firstWhere((a) => a.id == id).package;

  test('the never-close list holds every protected package and the front app', () {
    bool nc(String p) => neverClose(p,
        front: 'org.front', ime: 'com.google.android.inputmethod.latin', launcher: 'in.abhijithvijayan.opendash', catalog: appCatalog);
    for (final p in [
      'in.abhijithvijayan.opendash',
      'in.abhijithvijayan.opendash.helper',
      'com.olaelectric.hmiclient',
      'com.olaelectric.anything',
      'com.android.hmiserverapp',
      'com.ola.x',
      'com.hxmst.otablocker',
      'com.google.android.inputmethod.latin',
      'com.android.systemui',
      'org.front',
      pkg('android-auto'),
      pkg('carplay'),
      pkg('maps'),
    ]) {
      expect(nc(p), isTrue, reason: p);
    }
    expect(nc('org.videolan.vlc'), isFalse);
  });

  late MockPlatformService platform;
  late ProviderContainer c;
  setUp(() {
    platform = MockPlatformService()
      ..recent = RecentRead(apps: [
        const RecentApp('org.videolan.vlc', 30),
        RecentApp(pkg('android-auto'), 20),
        RecentApp(pkg('weather'), 10),
      ]);
    c = ProviderContainer(overrides: [platformServiceProvider.overrideWithValue(platform)]);
    addTearDown(c.dispose);
  });

  test('Recent lists newest first without protected apps', () async {
    await c.read(recentAppsProvider.notifier).refresh();
    expect(c.read(recentAppsProvider)!.map((a) => a.package), ['org.videolan.vlc', pkg('weather')]);
    expect(_logged('apps', 'recent').single, {'n': 2});
  });

  test('without usage access there is no Recent row', () async {
    platform.recent = null;
    await c.read(recentAppsProvider.notifier).refresh();
    expect(c.read(recentAppsProvider), isNull);
  });

  test('Close calls the polite close and hides the entry until the app is next opened', () async {
    await c.read(recentAppsProvider.notifier).refresh();
    await c.read(recentAppsProvider.notifier).close('org.videolan.vlc');
    expect(platform.closed, ['org.videolan.vlc']);
    expect(c.read(recentAppsProvider)!.map((a) => a.package), isNot(contains('org.videolan.vlc')));
    await c.read(recentAppsProvider.notifier).refresh();
    expect(c.read(recentAppsProvider)!.map((a) => a.package), isNot(contains('org.videolan.vlc')));
    platform.recent = RecentRead(apps: [const RecentApp('org.videolan.vlc', 40)]);
    await c.read(recentAppsProvider.notifier).refresh();
    expect(c.read(recentAppsProvider)!.first.package, 'org.videolan.vlc');
  });

  test('Close all logs only a count', () async {
    await c.read(recentAppsProvider.notifier).refresh();
    await c.read(recentAppsProvider.notifier).closeAll();
    expect(platform.closed, ['org.videolan.vlc', pkg('weather')]);
    expect(_logged('apps', 'clear').single, {'count': 2});
    expect(c.read(recentAppsProvider), isEmpty);
  });

  test('nothing protected is ever closed, even if asked', () async {
    await c.read(recentAppsProvider.notifier).refresh();
    await c.read(recentAppsProvider.notifier).close('com.hxmst.otablocker');
    await c.read(recentAppsProvider.notifier).close(pkg('android-auto'));
    expect(platform.closed, isEmpty);
  });

  test('top gives the newest few', () async {
    await c.read(recentAppsProvider.notifier).refresh();
    expect(c.read(recentAppsProvider.notifier).top(1).map((a) => a.package), ['org.videolan.vlc']);
  });
}
