import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/rpm_ratio.dart';

/// A ride across [speeds], each reading the motor at [ratio] give or take
/// a little, stored as whole units as HHMIS sends them.
RpmRatio? ride(RpmRatioLearner l, double ratio, Iterable<int> speeds, {int seed = 1}) {
  final r = Random(seed);
  RpmRatio? adopted;
  for (final s in speeds) {
    final rpm = (s * ratio * (0.97 + r.nextDouble() * 0.06)).floor();
    adopted = l.note(s, rpm) ?? adopted;
  }
  return adopted;
}

Iterable<int> sweep(int from, int to, int times) sync* {
  for (var i = 0; i < times; i++) {
    for (var s = from; s <= to; s++) {
      yield s;
    }
  }
}

void main() {
  test('learns a Gen 1 ratio from stored, cut-down rpm across two bands', () {
    final l = RpmRatioLearner();
    final adopted = ride(l, 0.31, sweep(16, 60, 4));
    expect(adopted, isNotNull);
    expect(adopted!.ratio, closeTo(0.31, 0.02));
    expect(adopted.bands, greaterThanOrEqualTo(2));
    expect(l.adopted, adopted.ratio);
  });

  test('learns a Gen 3 whole-rpm ratio as well', () {
    final l = RpmRatioLearner();
    expect(ride(l, 36.24, sweep(16, 60, 4))!.ratio, closeTo(36.24, 0.5));
  });

  test('one speed band is not enough, however many samples', () {
    final l = RpmRatioLearner();
    expect(ride(l, 0.31, sweep(16, 29, 30)), isNull);
    expect(l.adopted, 0);
  });

  test('a speed frozen at 0 teaches nothing', () {
    final l = RpmRatioLearner();
    for (var rpm = 1; rpm < 2000; rpm++) {
      expect(l.note(0, rpm), isNull);
    }
    expect(l.assess(), isNull);
  });

  test('a speed frozen at one value while the motor varies is too spread to adopt', () {
    final l = RpmRatioLearner();
    for (var i = 0; i < 400; i++) {
      expect(l.note(40, 1 + i % 37), isNull);
      expect(l.note(20, 1 + (i * 7) % 37), isNull);
    }
    expect(l.adopted, 0);
  });

  test('bands that disagree are not adopted', () {
    final l = RpmRatioLearner();
    ride(l, 0.31, sweep(16, 29, 6));
    expect(ride(l, 0.5, sweep(30, 49, 6), seed: 2), isNull);
    expect(l.adopted, 0);
  });

  test('an adopted ratio stays put through ordinary rides and follows a real change', () {
    final l = RpmRatioLearner(adopted: 0.31);
    expect(ride(l, 0.32, sweep(16, 60, 4)), isNull, reason: 'within the re-adopt margin');
    expect(l.adopted, 0.31);
    final moved = ride(l, 36.24, sweep(16, 60, 8));
    expect(moved, isNotNull);
    expect(moved!.previous, 0.31);
    expect(l.adopted, closeTo(36.24, 0.5));
  });

  test('kept with a schema', () {
    expect(RpmRatio.decode(RpmRatio.encode(0.3125)), 0.3125);
    expect(RpmRatio.decode(''), 0);
    expect(RpmRatio.decode('0.31'), 0, reason: 'no schema');
    expect(RpmRatio.decode('9|0.31'), 0, reason: 'another schema');
    expect(RpmRatio.decode('1|-3'), 0);
    expect(RpmRatio.decode('1|NaN'), 0);
  });
}
