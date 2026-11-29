import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/wifi_name.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import 'prompt_surface.dart';
import 'riding_lockout.dart';

/// Android's location dialog, which is what lets it name the connected
/// Wi-Fi network (`MainActivity.requestWifiNameAccess`). `adb install -g`
/// grants it; an update through Android's installer does not.
class WifiNameBridge {
  const WifiNameBridge();

  static const _channel = MethodChannel('in.abhijithvijayan.opendash.platform');

  Future<bool> request() async {
    try {
      return await _channel.invokeMethod<bool>('requestWifiNameAccess') ?? false;
    } catch (e) {
      logEvent('wifi', 'access_error', {'error': e is PlatformException ? e.code : e.runtimeType.toString()});
      return false;
    }
  }

  Future<void> dismiss() async {
    try {
      await _channel.invokeMethod<bool>('dismissWifiNameAccess');
    } catch (_) {}
  }
}

final wifiNameBridgeProvider = Provider<WifiNameBridge>((_) => const WifiNameBridge());

/// True once the rider has refused the location dialog in this run: they
/// are not asked again, and Connectivity's Wi-Fi row stays as it was before
/// OpenDash could name the network.
final wifiNameAccessProvider = NotifierProvider<WifiNameAccess, bool>(WifiNameAccess.new);

class WifiNameAccess extends Notifier<bool> {
  bool _asking = false;
  bool _dismissed = false;

  @override
  bool build() {
    onRidingLockout(ref, _dismiss);
    onLock(ref, _dismiss);
    return false;
  }

  /// Connectivity was opened. The dialog is another app's window over the
  /// dashboard: only then, unlocked and stopped, on our own screen, with a
  /// Wi-Fi network Android would not name for want of the permission.
  void screenOpened() {
    final v = ref.read(vehicleProvider);
    if (state || _asking || !v.wifiConnected || v.wifiName.reason != WifiNameReason.permission) return;
    if (v.locked || ref.read(ridingLockoutProvider) || !ref.read(ownScreenVisibleProvider)) return;
    _ask();
  }

  Future<void> _ask() async {
    _asking = true;
    _dismissed = false;
    final granted = await ref.read(wifiNameBridgeProvider).request();
    _asking = false;
    if (!ref.mounted) return;
    logEvent('wifi', 'access_ask', {'granted': granted, 'dismissed': _dismissed});
    if (!granted && !_dismissed) state = true;
  }

  void _dismiss() {
    if (!_asking || _dismissed) return;
    _dismissed = true;
    ref.read(wifiNameBridgeProvider).dismiss();
  }
}
