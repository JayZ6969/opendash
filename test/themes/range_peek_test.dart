import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/state/battery_health_state.dart';
import 'package:opendash/state/range_readout.dart';
import 'package:opendash/state/riding_settings.dart';
import 'package:opendash/themes/engine/core_kit.dart';

// Every theme draws its range from core's RangeView and core owns the tap
// on it, so the scooter's own estimate is a tap away on all of them, not
// only on Classic (owner, 2026-12-01).
void main() {
  setUp(() => AnalyticsLogger.instance.resetForTest());

  test('a tap puts the scooter\'s estimate in the learned range\'s place for a few seconds', () {
    fakeAsync((async) {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(rangeViewProvider, (_, _) {});
      expect(c.read(rangeReadoutProvider).kind, RangeKind.trueRange);
      expect(c.read(rangeViewProvider).word, 'RANGE');

      c.read(rangePeekProvider.notifier).tap();
      final peek = c.read(rangeViewProvider);
      expect(peek.peek, isTrue);
      expect(peek.word, 'BY SCOOTER');
      expect(peek.value, c.read(trueRangeProvider).stockRangeKm);
      expect(peek.approx || peek.seen, isFalse, reason: 'drawn at full strength');
      expect(AnalyticsLogger.instance.recent('ui', 'tap').single['data'], {'target': 'range-peek'});

      async.elapse(RangePeek.showFor);
      expect(c.read(rangeViewProvider).peek, isFalse);
      expect(c.read(rangeViewProvider).word, 'RANGE');
    });
  });

  test('nothing to peek at while the scooter\'s own figure is the one shown', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(ridingSettingsProvider.notifier).forceFeature(RidingFeature.predictedRange, false);
    c.read(rangePeekProvider.notifier).tap();
    expect(c.read(rangeViewProvider).peek, isFalse);
  });

  test('a peek ends when the learned range stops being the one shown', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.listen(rangeViewProvider, (_, _) {});
    c.read(rangePeekProvider.notifier).tap();
    expect(c.read(rangeViewProvider).peek, isTrue);
    c.read(ridingSettingsProvider.notifier).forceFeature(RidingFeature.predictedRange, false);
    expect(c.read(rangePeekProvider), isFalse);
  });
}
