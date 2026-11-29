/// Why Android gave no name for the connected Wi-Fi network: it needs the
/// location permission, and location switched on, to say it.
enum WifiNameReason {
  none('none'),
  permission('permission'),
  locationOff('location_off');

  const WifiNameReason(this.wire);
  final String wire;

  static WifiNameReason parse(Object? raw) => switch (raw) {
        'permission' => permission,
        'location_off' => locationOff,
        _ => none,
      };
}

/// The connected Wi-Fi network as `SystemStatus.kt` reads it (`_wifiSsid`):
/// its name ('' when Android would not say), its signal on the status bar's
/// 0-4 scale, and why the name is missing. The name never reaches a log.
class WifiName {
  const WifiName({this.ssid = '', this.level, this.reason = WifiNameReason.none});

  final String ssid;
  final int? level;
  final WifiNameReason reason;

  bool get known => ssid.isNotEmpty;

  static WifiName? fromRaw(Object? raw) {
    if (raw is! Map) return null;
    final ssid = raw['ssid'];
    final level = raw['level'];
    return WifiName(
      ssid: ssid is String ? ssid : '',
      level: level is int && level >= 0 ? level.clamp(0, 4) : null,
      reason: WifiNameReason.parse(raw['reason']),
    );
  }

  @override
  bool operator ==(Object other) => other is WifiName && other.ssid == ssid && other.level == level && other.reason == reason;

  @override
  int get hashCode => Object.hash(ssid, level, reason);

  @override
  String toString() => 'WifiName(known: $known, level: $level, reason: ${reason.wire})';
}
