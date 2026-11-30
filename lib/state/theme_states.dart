import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/catalog_format.dart';
import '../services/analytics_logger.dart';
import '../services/build_info.dart';
import '../services/prefs_service.dart';
import '../themes/engine/theme_api.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'catalog_state.dart';
import 'ota_state.dart';
import 'riding_lockout.dart';
import 'theme_choice.dart';
import 'theme_offer.dart';
import 'theme_state.dart';
import 'theme_trial.dart';
import 'whats_new.dart';

/// What the catalogue says of one registered theme.
class ThemeState {
  const ThemeState({this.channel = 'stable', this.withdrawn = false, this.forNewer = false, this.message = ''});

  /// `stable` or `beta`; anything else is a channel this build does not
  /// know, which nobody may pick ([themeRefusalProvider]).
  final String channel;

  /// Taken off: nobody may pick it, and whoever has it is moved to Classic.
  final bool withdrawn;

  /// Its `minOpenDash` is above this build: taken off here as if withdrawn.
  /// That is how a theme is withdrawn from some builds only, and how both
  /// apps agree on what a build offers.
  final bool forNewer;

  /// Withdrawn, or for a newer OpenDash: whoever has it is moved to Classic.
  bool get takenOff => withdrawn || forNewer;

  /// What the rider is told when it is taken off; empty for the default.
  final String message;

  bool get beta => channel == 'beta';

  bool get channelKnown => channel == 'stable' || channel == 'beta';

  @override
  bool operator ==(Object other) =>
      other is ThemeState &&
      other.channel == channel &&
      other.withdrawn == withdrawn &&
      other.forNewer == forNewer &&
      other.message == message;
  @override
  int get hashCode => Object.hash(channel, withdrawn, forNewer, message);
  @override
  String toString() =>
      'ThemeState($channel${withdrawn ? ', withdrawn' : ''}${forNewer ? ', for a newer build' : ''}${message.isEmpty ? '' : ', "$message"'})';
}

/// Every registered theme's state, by id, from the catalogue in use. One the
/// catalogue leaves out is stable and not withdrawn; one it has on a channel
/// this build does not know keeps that channel and fails closed (a newer
/// channel is never taken for stable). A catalogue id this build has no
/// theme for is ignored. Classic is the fallback, so nothing the catalogue
/// says can take it away. One whose `minOpenDash` is above this build is
/// [ThemeState.forNewer], judged only once the build is known.
final themeStatesProvider =
    Provider<Map<String, ThemeState>>((ref) => themeStatesFrom(ref.watch(catalogThemesProvider), build: BuildInfo.number));

/// [themeStatesProvider] from a catalogue's theme entries, for the boot path
/// too, before any provider exists. [build]: this OpenDash's, null when not
/// known.
Map<String, ThemeState> themeStatesFrom(List<Map<String, Object?>> themes, {required int? build}) {
  final byId = {for (final e in themes) e['id']: e};
  return {
    for (final t in themeRegistry)
      t.id: switch (byId[t.id]) {
        final e? when t.id != classicTheme.id => ThemeState(
            channel: channelOk(e) ? (isBeta(e) ? 'beta' : 'stable') : '${e['channel']}',
            withdrawn: e['withdrawn'] == true,
            forNewer: build != null && e['minOpenDash'] is int && (e['minOpenDash']! as int) > build,
            message: e['message'] is String ? e['message']! as String : '',
          ),
        _ => const ThemeState(),
      },
  };
}

/// Why [id] may not be picked now: `withdrawn`, `build` (for a newer
/// OpenDash), `channel` (a beta theme for a stable rider, or a channel this
/// build does not know), or null when it may. The rider's own theme is never
/// off their channel: leaving beta keeps it.
final themeRefusalProvider = Provider.family<String?, String>((ref, id) {
  final state = ref.watch(themeStatesProvider)[id];
  if (state == null) return null;
  if (state.withdrawn) return 'withdrawn';
  if (state.forNewer) return 'build';
  final onChannel = state.channelKnown && (!state.beta || ref.watch(betaChannelProvider));
  if (!onChannel && id != ref.watch(storedThemeIdProvider)) return 'channel';
  return null;
});

/// The registered themes the rider may pick, in registry order: not
/// withdrawn and on their channel, plus their own beta theme if they left
/// beta on it.
final selectableThemesProvider = Provider<List<DashSkin>>((ref) => [
      for (final t in themeRegistry)
        if (ref.watch(themeRefusalProvider(t.id)) == null) t,
    ]);

/// A theme the catalogue took off, moving its rider to Classic: at boot
/// ([atBoot]) or at the first moment the scooter is not moving, never on
/// the move. The state is the id whose dialog waits for the rider's OK.
final themeWithdrawalProvider = NotifierProvider<ThemeWithdrawal, String?>(ThemeWithdrawal.new);

class ThemeWithdrawal extends Notifier<String?> {
  /// Before the container is built, so the first frame never draws a theme
  /// taken off. Goes by [bootCatalogThemes]: no signature can be checked
  /// here, so a kept copy counts only if it verified on an earlier run.
  static void atBoot({String? bundledJson}) {
    final id = ThemeChoice.load().theme;
    final states = themeStatesFrom(bootCatalogThemes(bundledJson: bundledJson), build: BuildInfo.number);
    if (states[id]?.takenOff ?? false) _withdraw(id, at: 'boot');
  }

  /// Stores Classic for a rider on [id], with Classic's own choices as they
  /// were kept; offers [id] again once it is back; raises its dialog unless
  /// this rider was told about [id] before. True when it raised it.
  static bool _withdraw(String id, {required String at}) {
    if (id == classicTheme.id) return false;
    ThemeChoice.load().switchTo(classicTheme.id).save();
    List<String> list(String key) => PrefsService.getString(key, '').split(',').where((s) => s.isNotEmpty).toList();
    PrefsService.setString(PrefsKeys.themeSeen, (list(PrefsKeys.themeSeen)..remove(id)).join(','));
    final shown = list(PrefsKeys.themeWithdrawnShown);
    final tell = !shown.contains(id);
    if (tell) {
      PrefsService.setString(PrefsKeys.themeWithdrawnShown, [...shown, id].join(','));
      PrefsService.setString(PrefsKeys.themeWithdrawnPending, id);
    }
    logEvent('theme', 'withdrawn', {'theme': id, 'at': at, 'dialog': tell});
    return tell;
  }

  @override
  String? build() {
    ref.listen(themeStatesProvider, (_, _) => _check());
    ref.listen(storedThemeIdProvider, (_, _) => _check());
    ref.listen(ridingLockoutProvider, (_, _) => _check());
    // Providers may not change while this one builds.
    Future.microtask(_check);
    final pending = PrefsService.getString(PrefsKeys.themeWithdrawnPending, '');
    return pending.isEmpty ? null : pending;
  }

  void _check() {
    if (!ref.mounted || ref.read(ridingLockoutProvider)) return;
    final states = ref.read(themeStatesProvider);
    final trial = ref.read(themeTrialProvider);
    if (trial != null && (states[trial.to]?.takenOff ?? false)) ref.read(themeTrialProvider.notifier).revert('withdrawn');
    final id = ref.read(storedThemeIdProvider);
    if (!(states[id]?.takenOff ?? false) || id == classicTheme.id) return;
    if (ref.read(themeGuideProvider)?.theme == id) ref.read(themeGuideProvider.notifier).close();
    final tell = _withdraw(id, at: 'stop');
    ref.read(storedThemeIdProvider.notifier).set(classicTheme.id);
    ref.read(themeProvider.notifier).show(ThemeChoice.load().shownPalette);
    ref.invalidate(dayNightStylesProvider);
    if (tell) state = id;
  }

  void ok() {
    final id = state;
    if (id == null) return;
    PrefsService.remove(PrefsKeys.themeWithdrawnPending);
    logEvent('theme', 'withdrawn_seen', {'theme': id});
    state = null;
  }
}

/// The "taken off" dialog may be up now: our home screen, unlocked, proven
/// stopped and nothing else asking. A ride hides it until the next stop.
final themeWithdrawnCardProvider = Provider<({String theme, String message})?>((ref) {
  final id = ref.watch(themeWithdrawalProvider);
  if (id == null || !ref.watch(homeQuietProvider)) return null;
  final message = ref.watch(themeStatesProvider)[id]?.message ?? '';
  return (theme: id, message: message.isEmpty ? "It's being fixed. Your dashboard is back on Classic." : message);
});
