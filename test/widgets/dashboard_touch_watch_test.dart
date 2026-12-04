import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/touch_watch.dart';
import 'package:opendash/themes/classic/classic_theme.dart';

import '../conformance/support.dart';

void main() {
  testWidgets('taps on the Classic dashboard background reach the touch watch', (tester) async {
    final dash = await Dash.boot(tester, profiles[1], theme: const ClassicTheme());
    // Empty dashboard background below the status strip on the 800×480 display.
    const background = Offset(5, 45);
    for (final state in [VehicleState.parked, VehicleState.ready]) {
      dash.vehicle.setVehicleState(state);
      await dash.settle();
      for (var i = 0; i < TouchWatch.missesToTell; i++) {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'in.abhijithvijayan.opendash.touch',
          const StandardMethodCodec().encodeMethodCall(const MethodCall('native_down', {})),
          (_) {},
        );
        await tester.tapAt(background);
        await tester.pump(const Duration(milliseconds: 750));
      }
      await tester.pump(TouchWatch.answerWithin);
      expect(dash.container.read(touchWatchProvider), isNull, reason: state.name);
    }
  });
}
