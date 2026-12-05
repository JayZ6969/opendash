import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../providers/vehicle_provider.dart';
import '../services/analytics_logger.dart';
import '../services/bt_bridge.dart';
import 'scooter_capabilities.dart';
import 'toast_state.dart';

/// The parental time and geo fences, as stock `ParentalControlInfoManager`
/// checks them: HPMS keeps the fences and says whether the rider is inside
/// (`isInsideTimeFence` / `isInsideGeoFence`, true when no fence is on).
/// Leaving park outside one tells the rider and the owner's app
/// (`sendClientAlertToCCM`); coming to a stop outside one after moving
/// tells the rider again.
///
/// Not here: stock's 5 s re-check while riding inside a fence, which it
/// runs only when HPMS's pushed `TimeFenceData` / `GeoFenceData` say the
/// feature is on; OpenDash does not subscribe to those callbacks.
final parentalFenceProvider = NotifierProvider<ParentalFenceNotifier, void>(ParentalFenceNotifier.new);

class ParentalFenceNotifier extends Notifier<void> {
  /// Stock `NotificationText`, each a red 3 s popup.
  static const timeBreached = 'Your time-bound access has ended';
  static const geoBreached = 'You are restricted to ride in this location';
  static const bothBreached = 'You have breached both the location and time restriction.';

  bool _moved = false;

  @override
  void build() {
    ref.listen(vehicleProvider.select((v) => v.vehicleState.motorOn && !v.locked), (was, on) {
      if (on && was == false) {
        _check(alert: true);
      } else if (!on) {
        _moved = false;
      }
    });
    ref.listen(vehicleProvider.select((v) => v.speed > 0), (_, moving) {
      if (moving) {
        _moved = true;
      } else if (_moved && ref.read(vehicleProvider).vehicleState.motorOn) {
        _check(alert: false);
      }
    });
  }

  Future<void> _check({required bool alert}) async {
    if (ref.read(scooterCapabilitiesProvider).software == null) return;
    final time = await _hpms('isInsideTimeFence');
    final geo = await _hpms('isInsideGeoFence');
    final outTime = time == false, outGeo = geo == false;
    if (!outTime && !outGeo) return;
    logEvent('safety', 'fence_breached', {'time': outTime, 'geo': outGeo, 'at': alert ? 'start' : 'stop'});
    ref.read(toastProvider.notifier).show(
          outTime && outGeo ? bothBreached : outTime ? timeBreached : geoBreached,
          type: ToastType.error,
          duration: const Duration(seconds: 3),
        );
    if (!alert) return;
    if (outTime) await _hpms('sendClientAlertToCCM', alert: 'TIME_FENCE_ALERT');
    if (outGeo) await _hpms('sendClientAlertToCCM', alert: 'GEO_FENCE_ALERT');
  }

  Future<Object?> _hpms(String method, {String? alert}) async {
    try {
      final answer = await ref.read(btBridgeProvider).invoke('hpmsFence', {
        'method': method,
        'alert': alert,
        'state': HhmisCmd.vehicleStateMotorOn,
      });
      if (alert != null) logEvent('safety', 'fence_alert', {'alert': alert, 'ok': true});
      return answer;
    } catch (e) {
      logEvent('safety', 'fence_hpms_error', {
        'method': method,
        'alert': alert,
        'error': e is PlatformException ? e.code : e.runtimeType.toString(),
      });
      return null;
    }
  }
}
