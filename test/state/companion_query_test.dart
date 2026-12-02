import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/companion_query.dart';

void main() {
  const parked = VehicleData(vehicleState: VehicleState.parked, lockState: 0, hhmisConnected: true);

  test('parked, stopped and unplugged: the companion may restart', () {
    expect(companionRestartCheck(parked), {'v': 1, 'live': true, 'ok': true});
  });

  test('moving, motor on or charging: refused, with the reason the dashboard gives', () {
    expect(companionRestartCheck(parked.copyWith(speed: 30)), {'v': 1, 'live': true, 'ok': false, 'why': 'Park the scooter to restart'});
    expect(companionRestartCheck(parked.copyWith(vehicleState: VehicleState.ready))['ok'], isFalse);
    expect(companionRestartCheck(parked.copyWith(chargeMode: 3)), {'v': 1, 'live': true, 'ok': false, 'why': 'Unplug the charger to restart'});
  });

  test('no live data: not ok, no reason; the companion asks the rider', () {
    final a = companionRestartCheck(parked.copyWith(hhmisConnected: false, vehicleState: VehicleState.riding));
    expect(a, {'v': 1, 'live': false, 'ok': false});
  });
}
