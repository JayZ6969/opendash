import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import '../services/platform_provider.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'ota_state.dart';
import 'theme_states.dart';
import 'theme_trial.dart';

final themeHandoffProvider = NotifierProvider<ThemeHandoff, void>(ThemeHandoff.new);

/// The theme the rider picked in the companion phone app while installing:
/// `companion/theme-pending.json`, `{"v":1,"theme":<id>,"from":"companion"}`.
/// Kept as if picked in Settings → Display, then removed.
///
/// The phone writes it while OpenDash is stopped, just before starting it,
/// or, on a first install (no folder to write into yet), just after. So a
/// theme the rider keeps on the scooter during this run was chosen after
/// the phone's pick, and wins. Times are not compared: the head unit's clock
/// boots at the firmware date, and a push keeps the phone's file time.
class ThemeHandoff extends Notifier<void> {
  static const lookEvery = Duration(seconds: 5);
  static const lookFor = Duration(minutes: 3);

  Timer? _timer;
  bool _riderChose = false;
  bool _applying = false;
  bool _busy = false;

  @override
  void build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(storedThemeIdProvider, (_, _) {
      if (!_applying) _riderChose = true;
    });
    _timer = Timer.periodic(lookEvery, (t) {
      if (t.tick * lookEvery.inSeconds > lookFor.inSeconds) return t.cancel();
      unawaited(look());
    });
    Future.microtask(look);
  }

  Future<void> look() async {
    if (_busy) return;
    _busy = true;
    try {
      // A channel sent with the theme is taken first: a beta theme sent
      // with the beta channel would otherwise be refused as off it.
      await ref.read(otaProvider.notifier).takeChannel();
      if (!ref.mounted) return;
      final platform = ref.read(platformServiceProvider);
      final raw = await platform.companionThemePending();
      if (raw == null || !ref.mounted) return;
      await platform.companionThemePendingClear();
      if (!ref.mounted) return;
      _take(raw);
    } catch (_) {
      // Left for the next look, or the next start.
    } finally {
      _busy = false;
    }
  }

  void _take(String raw) {
    Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      json = null;
    }
    final theme = json is Map && json['v'] == 1 && json['theme'] is String ? json['theme'] as String : null;
    void log(bool applied, String reason) =>
        logEvent('theme', 'handoff', {'theme': theme, 'applied': applied, 'reason': reason});
    if (theme == null) return log(false, 'unreadable');
    if (!themeRegistry.any((t) => t.id == theme)) return log(false, 'unknown_theme');
    // One naming the rider's own theme changes nothing, so it is never
    // refused, even withdrawn: that switch is the withdrawal's.
    final refusal = theme == ref.read(storedThemeIdProvider) ? null : ref.read(themeRefusalProvider(theme));
    if (refusal != null) {
      logEvent('theme', 'refused', {'theme': theme, 'reason': refusal});
      return log(false, refusal);
    }
    if (_riderChose) return log(false, 'rider_chose');
    ref.read(themeTrialProvider.notifier).revert('companion');
    _applying = true;
    try {
      keepTheme(ref, theme);
    } finally {
      _applying = false;
    }
    log(true, 'kept');
  }
}
