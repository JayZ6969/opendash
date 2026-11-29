import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What OpenDash itself put over its own screen and is waiting on the rider
/// for: an app's installer, OpenDash's own update, an app just launched.
/// While any is held the rider counts as present for the vehicle's idle
/// lock (`AidlVehicleNotifier._updateIdleLock`, the island's `awake`).
///
/// Android's installer is a translucent dialog: OpenDash is only inactive
/// under it, so no island and no background touches, and the dashboard's
/// own sender said "not touched" every second. A rider reading it for a
/// minute with the stand down would have been locked mid-install.
final presenceHoldProvider = NotifierProvider<PresenceHold, Set<String>>(PresenceHold.new);

class PresenceHold extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void set(String why, bool on) {
    if (state.contains(why) == on) return;
    state = on ? {...state, why} : ({...state}..remove(why));
  }
}
