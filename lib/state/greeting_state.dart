import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import 'profile_state.dart';
import '../services/trusted_clock.dart';

/// "Good morning, Owner" by the hour: morning 5-11, afternoon 12-16,
/// evening otherwise. An empty name drops the comma.
String greetingFor(DateTime now, String name) {
  final h = now.hour;
  final part = h >= 5 && h < 12
      ? 'Good morning'
      : h >= 12 && h < 17
          ? 'Good afternoon'
          : 'Good evening';
  final n = name.trim();
  return n.isEmpty ? part : '$part, $n';
}

final greetingProvider = NotifierProvider<GreetingNotifier, String?>(GreetingNotifier.new);

/// Welcome line, once per boot for each rider, at their first unlock. On
/// the head unit `RiderNotifier` says who unlocked once HPMS answers
/// ([greet]); elsewhere there is one rider. Who was greeted is kept in
/// memory only.
class GreetingNotifier extends Notifier<String?> {
  static const showFor = Duration(seconds: 3);
  static const nameMax = 24;
  final _greeted = <String?>{};
  Timer? _timer;

  @override
  String? build() {
    ref.onDispose(() => _timer?.cancel());
    if (!useAidlVehicle) {
      ref.listen(vehicleProvider.select((v) => v.locked), (prev, locked) {
        if (prev == true && !locked) greet(rider: null);
      });
    }
    return null;
  }

  /// [rider] just unlocked (null: not known): greeted by [name], or by
  /// the profile's name when none is given, unless already this boot.
  void greet({required String? rider, String? name}) {
    if (!_greeted.add(rider)) return;
    show(name: name);
  }

  void show({DateTime? now, String? name}) {
    final n = (name ?? ref.read(profileProvider).name).trim();
    final shown = n.runes.length > nameMax ? String.fromCharCodes(n.runes.take(nameMax)).trimRight() : n;
    // No "Good evening" off a clock that cannot be right.
    state = now == null && !TrustedClock.trusted
        ? (shown.isEmpty ? 'Hello' : 'Hello, $shown')
        : greetingFor(now ?? TrustedClock.wall(), shown);
    _timer?.cancel();
    _timer = Timer(showFor, () {
      _timer = null;
      state = null;
    });
  }
}
