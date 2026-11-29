import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

import 'support.dart';

/// What a riding second costs each theme, against Classic: speed and power
/// change every frame, as at 30 Hz on a ride. The machine running this is
/// not the head unit, so only the ratio means anything: a theme several
/// times Classic's cost would drop frames there.
const maxRatio = 2.5;

Future<double> rideCost(WidgetTester tester, DashSkin theme) async {
  final d = await Dash.boot(tester, profiles.first, theme: theme);
  d.vehicle
    ..setVehicleState(VehicleState.ready)
    ..setSideStand(false)
    ..setSpeed(40);
  await d.settle();
  // Warm up, then take the median of five runs of 60 frames.
  final runs = <int>[];
  for (var run = 0; run < 6; run++) {
    final watch = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      d.vehicle
        ..setSpeed(40 + i % 30)
        ..setPower((i % 20) * 0.5);
      await tester.pump(const Duration(milliseconds: 33));
    }
    watch.stop();
    if (run > 0) runs.add(watch.elapsedMicroseconds);
  }
  runs.sort();
  return runs[runs.length ~/ 2].toDouble();
}

void main() {
  setUpAll(loadDashFonts);

  final costs = <String, double>{};
  for (final theme in themeRegistry) {
    testWidgets('${theme.id}: a riding second', (tester) async {
      costs[theme.id] = await rideCost(tester, theme);
    });
  }

  test('no theme costs several times what Classic does', () {
    final classic = costs['classic']!;
    for (final MapEntry(:key, :value) in costs.entries) {
      // ignore: avoid_print
      print('frame cost $key: ${(value / classic).toStringAsFixed(2)} x Classic');
      expect(value / classic, lessThanOrEqualTo(maxRatio), reason: key);
    }
  });
}
