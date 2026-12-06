import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/island_guide.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  test('five steps, in order', () => expect(GuideStep.values.map((s) => s.name), ['tap', 'pullDown', 'pullUp', 'hold', 'nav']));

  test('each step waits for its gesture or Next, and is kept', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final g = c.read(islandGuideProvider.notifier);
    expect(c.read(islandGuideProvider), GuideStep.tap);
    g.heard('pull_down');
    expect(c.read(islandGuideProvider), GuideStep.tap, reason: 'not its gesture');
    g.heard('tap');
    expect(c.read(islandGuideProvider), GuideStep.pullDown);
    g.next();
    expect(c.read(islandGuideProvider), GuideStep.pullUp);
    expect(PrefsService.getInt(PrefsKeys.islandGuide, 0), 2);
    final again = ProviderContainer();
    addTearDown(again.dispose);
    expect(again.read(islandGuideProvider), GuideStep.pullUp);
  });

  test('Skip ends it for good; Replay starts it again', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(islandGuideProvider.notifier).skip();
    expect(c.read(islandGuideProvider), isNull);
    expect(PrefsService.getInt(PrefsKeys.islandGuide, 0), 5);
    c.read(islandGuideProvider.notifier).replay();
    expect(c.read(islandGuideProvider), GuideStep.tap);
    expect(AnalyticsLogger.instance.recent('island', 'guide').last['data'], {'step': 'tap', 'how': 'replay'});
  });
}
