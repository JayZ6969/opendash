import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';

/// Why the screen is not answering, as far as OpenDash can tell.
enum TouchLoss {
  /// Android lost the touchscreen: it went away or was disabled after it
  /// had been there.
  screenGone,

  /// Fingers reach OpenDash's window (Android says so) but the dashboard
  /// gets none of them.
  notReachingDashboard,
}

/// Android's side (`TouchWatch.kt`): what it reports, and a way to ask.
abstract class TouchWatchBridge {
  set onEvent(void Function(String method, Map<Object?, Object?> args)? handler);
  void askScreens();
}

class ChannelTouchWatchBridge implements TouchWatchBridge {
  static const _channel = MethodChannel('in.abhijithvijayan.opendash.touch');

  @override
  set onEvent(void Function(String method, Map<Object?, Object?> args)? handler) {
    // No binding in a plain provider test, no channel on the web.
    try {
      _channel.setMethodCallHandler(handler == null
          ? null
          : (call) async => handler(call.method, (call.arguments as Map?) ?? const {}));
    } catch (_) {}
  }

  @override
  void askScreens() {
    try {
      _channel.invokeMethod<void>('screens').catchError((Object _) {});
    } catch (_) {}
  }
}

final touchWatchBridgeProvider = Provider<TouchWatchBridge>((ref) => ChannelTouchWatchBridge());

final touchWatchProvider = NotifierProvider<TouchWatch, TouchLoss?>(TouchWatch.new);

/// Tells when the rider's fingers stop reaching the dashboard, and why if
/// it can: a touch that never reaches Android is invisible to an app, so a
/// silent panel with Android still listing it shows as nothing. Logged
/// (`touch.*`) so a "the screen did not respond" report can be read.
class TouchWatch extends Notifier<TouchLoss?> {
  /// How long after Android's touch the dashboard's own may come.
  static const answerWithin = Duration(seconds: 1);

  /// Touches in a row that Android saw and the dashboard did not.
  static const missesToTell = 3;

  int? _screens;
  bool _sawScreen = false;
  bool _dashboardTouched = false;
  Timer? _touchedFor;
  int _misses = 0;
  int _lostAtMicros = 0;
  final _checks = <Timer>{};

  @override
  TouchLoss? build() {
    final bridge = ref.watch(touchWatchBridgeProvider);
    bridge.onEvent = _onEvent;
    ref.onDispose(() {
      bridge.onEvent = null;
      _touchedFor?.cancel();
      for (final t in _checks) {
        t.cancel();
      }
    });
    // The count Kotlin sent at start went before this listened.
    bridge.askScreens();
    return null;
  }

  /// Every pointer down the dashboard's canvas receives, blocked or not.
  void dashboardTouched() {
    _dashboardTouched = true;
    _touchedFor?.cancel();
    _touchedFor = Timer(answerWithin + answerWithin ~/ 2, () => _dashboardTouched = false);
    _misses = 0;
    if (state == TouchLoss.notReachingDashboard) _recover();
  }

  void _onEvent(String method, Map<Object?, Object?> args) {
    switch (method) {
      case 'native_down':
        late final Timer check;
        check = Timer(answerWithin, () {
          _checks.remove(check);
          if (_dashboardTouched) return;
          _misses++;
          if (_misses >= missesToTell && state == null) _lose(TouchLoss.notReachingDashboard, {'misses': _misses});
        });
        _checks.add(check);
      case 'screens':
        final count = args['count'];
        if (count is! int) return;
        final before = _screens;
        _screens = count;
        if (count > 0) {
          _sawScreen = true;
          if (state == TouchLoss.screenGone) _recover();
        } else if (_sawScreen && before != 0 && state != TouchLoss.screenGone) {
          // Only a screen that was there and went: a head unit that never
          // listed one would otherwise carry the notice for good.
          _lose(TouchLoss.screenGone, {'why': args['why']});
        }
    }
  }

  void _lose(TouchLoss loss, Map<String, Object?> data) {
    _lostAtMicros = AnalyticsLogger.instance.monoMicros;
    logEvent('touch', 'lost', {'why': loss.name, ...data});
    state = loss;
  }

  void _recover() {
    logEvent('touch', 'back', {'why': state?.name, 'lost_ms': (AnalyticsLogger.instance.monoMicros - _lostAtMicros) ~/ 1000});
    _misses = 0;
    state = null;
  }
}
