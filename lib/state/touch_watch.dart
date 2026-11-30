import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import 'screen_state.dart';

/// Why the screen is not answering, as far as OpenDash can tell.
enum TouchLoss {
  /// Android lost the touchscreen: it went away or was disabled after it
  /// had been there.
  screenGone,

  /// Fingers reach OpenDash's window (Android says so) but the dashboard
  /// gets none of them.
  notReachingDashboard,

  /// The touch controller is busy (its interrupts climb) and no touch
  /// reaches OpenDash's window: the panel works, Android does not deliver.
  notReachingApp,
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

  /// A touchscreen Android drops and lists again within this is not lost:
  /// at every boot it went for 0.6 s (with a touchscreen config change).
  static const goneFor = Duration(seconds: 3);

  int? _screens;
  Timer? _goneCheck;
  bool _sawScreen = false;
  bool _dashboardTouched = false;
  Timer? _touchedFor;
  int _misses = 0;
  int _lostAtMicros = 0;
  bool _lockedWhileLost = false;
  bool _hinted = false;
  final _checks = <Timer>{};

  @override
  TouchLoss? build() {
    final bridge = ref.watch(touchWatchBridgeProvider);
    bridge.onEvent = _onEvent;
    ref.onDispose(() {
      bridge.onEvent = null;
      _touchedFor?.cancel();
      _goneCheck?.cancel();
      for (final t in _checks) {
        t.cancel();
      }
    });
    // Whether a lock came between the loss and touch coming back: says, in
    // the log, whether the hint's advice is what brings touch back.
    ref.listen(vehicleProvider.select((v) => v.locked), (_, locked) {
      if (locked && state != null) _lockedWhileLost = true;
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
    if (state == TouchLoss.notReachingDashboard || state == TouchLoss.notReachingApp) _recover();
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
          _goneCheck?.cancel();
          _goneCheck = null;
          if (state == TouchLoss.screenGone) _recover();
        } else if (_sawScreen && before != 0 && state != TouchLoss.screenGone) {
          // Only a screen that was there and went, and stays gone: a head
          // unit that never listed one would otherwise carry the notice for
          // good, and every boot drops it for a moment.
          final cause = args['why'];
          _goneCheck?.cancel();
          _goneCheck = Timer(goneFor, () {
            _goneCheck = null;
            if (_screens == 0 && state == null) _lose(TouchLoss.screenGone, {'cause': cause});
          });
        }
      case 'irq_without_touch':
        if (state == null) _lose(TouchLoss.notReachingApp, {'irq_per_s': args['irq_per_s']});
      case 'irq_ok':
        if (state == TouchLoss.notReachingApp) _recover();
    }
  }

  /// The notice has started showing the hint ([touchHintProvider]).
  void noteHinted(String where) {
    if (_hinted || state == null) return;
    _hinted = true;
    logEvent('touch', 'hint', {'where': where, 'after_s': (AnalyticsLogger.instance.monoMicros - _lostAtMicros) ~/ 1000000});
  }

  void _lose(TouchLoss loss, Map<String, Object?> data) {
    _lostAtMicros = AnalyticsLogger.instance.monoMicros;
    _lockedWhileLost = ref.read(vehicleProvider).locked;
    _hinted = false;
    logEvent('touch', 'lost', {'why': loss.name, ...data});
    state = loss;
  }

  void _recover() {
    logEvent('touch', 'back', {
      'why': state?.name,
      'lost_ms': (AnalyticsLogger.instance.monoMicros - _lostAtMicros) ~/ 1000,
      'hinted': _hinted,
      'locked_while_lost': _lockedWhileLost,
    });
    _misses = 0;
    state = null;
  }
}

/// True once touch has been lost for [TouchLongLost.after]: what clears
/// by itself has had its chance (earlier dead spells cleared in 5-76 s).
final touchLongLostProvider = NotifierProvider<TouchLongLost, bool>(TouchLongLost.new);

class TouchLongLost extends Notifier<bool> {
  static const after = Duration(seconds: 20);
  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(touchWatchProvider, (_, loss) {
      _timer?.cancel();
      _timer = null;
      if (loss == null) {
        state = false;
      } else {
        _timer = Timer(after, () => state = true);
      }
    }, fireImmediately: true);
    return false;
  }
}

/// What the notice asks of the rider once touch has stayed lost: on the
/// lock screen (already locked) to restart the scooter; on the dashboard,
/// only when proven stopped, to lock and try again, or restart. Null: the plain notice. Unproven
/// advice: `touch.back` logs whether a lock came before touch did.
final touchHintProvider = Provider<({String where, String message})?>((ref) {
  if (ref.watch(touchWatchProvider) == null || !ref.watch(touchLongLostProvider)) return null;
  if (ref.watch(screenStateProvider) == ScreenState.locked) {
    return (where: 'lock', message: "Touch isn't working. Try restarting the scooter");
  }
  if (!ref.watch(vehicleProvider.select((v) => v.provenStopped))) return null;
  return (where: 'dashboard', message: "Touch isn't working. Lock and try again, or restart");
});
