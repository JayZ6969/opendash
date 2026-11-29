import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../services/trusted_clock.dart';

/// The last SoC, range and odometer the scooter sent, kept across restarts.
/// After a restart with the scooter asleep the live values took 45 and 66
/// minutes to come on two scooters (audit 2026-11-29); these fill the gap,
/// dimmed. Presentation only: nothing decides on them, so they never go
/// into [VehicleData].
class LastKnown {
  const LastKnown({this.soc, this.rangeKm, this.odometer, this.seenAtMs});
  final int? soc;
  final int? rangeKm;
  final int? odometer;

  /// When they were last seen, by [TrustedClock]; null when it could not
  /// be right.
  final int? seenAtMs;

  static LastKnown decode(String s) {
    try {
      final m = jsonDecode(s) as Map<String, Object?>;
      int? i(String k) => m[k] is int ? m[k] as int : null;
      return LastKnown(soc: i('soc'), rangeKm: i('range'), odometer: i('odo'), seenAtMs: i('at'));
    } catch (_) {
      return const LastKnown();
    }
  }

  String encode() => jsonEncode({'soc': soc, 'range': rangeKm, 'odo': odometer, 'at': seenAtMs});
}

class LastKnownNotifier extends Notifier<LastKnown> {
  static const prefsKey = 'lastKnown';

  /// A value that has not changed is written again this often, so "when
  /// seen" is not just when it last moved.
  static const refreshEvery = Duration(minutes: 10);

  @override
  LastKnown build() {
    ref.listen(vehicleProvider, (_, v) => _see(v));
    final stored = LastKnown.decode(PrefsService.getString(prefsKey, ''));
    if (stored.soc != null || stored.rangeKm != null || stored.odometer != null) {
      final at = stored.seenAtMs;
      logEvent('vehicle', 'last_known_loaded', {
        'age_min': at == null || !TrustedClock.trusted ? null : (TrustedClock.now().millisecondsSinceEpoch - at) ~/ 60000,
      });
    }
    return stored;
  }

  void _see(VehicleData v) {
    if (!v.hhmisBacked || !v.hhmisKnown) return;
    final soc = v.socKnown ? v.batterySoc : state.soc;
    final range = v.rangeKnown ? v.range : state.rangeKm;
    final odo = v.odometer > 0 ? v.odometer : state.odometer;
    final at = TrustedClock.trusted ? TrustedClock.now().millisecondsSinceEpoch : null;
    final moved = soc != state.soc || range != state.rangeKm || odo != state.odometer;
    final last = state.seenAtMs;
    final due = at != null && (last == null || at - last >= refreshEvery.inMilliseconds);
    if (!moved && !due) return;
    state = LastKnown(soc: soc, rangeKm: range, odometer: odo, seenAtMs: at);
    PrefsService.setString(prefsKey, state.encode());
  }
}

final lastKnownProvider = NotifierProvider<LastKnownNotifier, LastKnown>(LastKnownNotifier.new);

/// What a screen shows, dimmed, while the live value is not known.
final staleSocProvider = Provider<int?>((ref) =>
    ref.watch(vehicleProvider.select((v) => v.socKnown)) ? null : ref.watch(lastKnownProvider.select((l) => l.soc)));

final staleRangeProvider = Provider<int?>((ref) =>
    ref.watch(vehicleProvider.select((v) => v.rangeKnown)) ? null : ref.watch(lastKnownProvider.select((l) => l.rangeKm)));

final staleOdometerProvider = Provider<int?>((ref) =>
    ref.watch(vehicleProvider.select((v) => !v.hhmisBacked || v.odometer > 0))
        ? null
        : ref.watch(lastKnownProvider.select((l) => l.odometer)));
