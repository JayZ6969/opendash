import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import 'scooter_restart.dart';

/// OpenDash's answer when the companion phone app asks, before restarting the
/// scooter, whether it may: the same rule as the dashboard's own Restart
/// Scooter ([canRestartScooter]), so a phone that connects mid-ride can't
/// restart a moving scooter. [live] false: the dashboard can't see the
/// scooter, and the companion asks the rider to confirm park instead, as
/// [restartAvailable] does here.
Map<String, Object?> companionRestartCheck(VehicleData v) {
  final live = hasLiveVehicleData(v);
  final ok = live && canRestartScooter(v);
  return {
    'v': 1,
    'live': live,
    'ok': ok,
    if (live && !ok) 'why': restartBlockedReason(v),
  };
}

/// Answers the companion's questions, which reach OpenDash as an adb
/// broadcast (`CompanionQuery.kt`). Read once at start-up so the handler is
/// in place; nothing is stored.
final companionQueryProvider = Provider<void>((ref) {
  const channel = MethodChannel('in.abhijithvijayan.opendash.companion_query');
  try {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'restartCheck') throw MissingPluginException();
      final answer = companionRestartCheck(ref.read(vehicleProvider));
      logEvent('recovery', 'companion_restart_check', {'live': answer['live'], 'ok': answer['ok']});
      return jsonEncode(answer);
    });
  } catch (_) {}
  ref.onDispose(() {
    try {
      channel.setMethodCallHandler(null);
    } catch (_) {}
  });
});
