import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../themes/engine/theme_api.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'theme_choice.dart';
import 'theme_trial.dart';
import 'whats_new.dart';

/// A registered theme the rider has never been offered (`PrefsKeys.themeSeen`)
/// and does not use. One card, once, per theme an update brings.
final themeOfferProvider = NotifierProvider<ThemeOffer, String?>(ThemeOffer.new);

class ThemeOffer extends Notifier<String?> {
  /// Once per start, before anything of this run is stored: every install
  /// knows only Classic, so a theme it has not been shown gets its card at
  /// the first calm stop. A fresh install once got none, on the idea that
  /// the themes are in Settings → Display; a fresh install then never met
  /// Apex (owner's install, 2026-11-30: setup, then nothing).
  ///
  /// An install that ran before on Classic is told once where its quick
  /// controls went ([ThemeMoved]); a fresh one ([firstStart]) never knew
  /// them anywhere else.
  static void decideSeen({bool firstStart = false}) {
    if (!PrefsService.has(PrefsKeys.themeSeen)) PrefsService.setString(PrefsKeys.themeSeen, classicTheme.id);
    if (!PrefsService.has(PrefsKeys.themeMoved)) {
      final kept = ThemeChoice.load().theme;
      PrefsService.setString(PrefsKeys.themeMoved, !firstStart && kept == classicTheme.id ? kept : '');
    }
  }

  @override
  String? build() {
    // Nothing decided (no stored prefs at all): nothing offered.
    if (!PrefsService.has(PrefsKeys.themeSeen)) return null;
    final seen = PrefsService.getString(PrefsKeys.themeSeen, '').split(',').toSet();
    final kept = ref.watch(storedThemeIdProvider);
    for (final t in themeRegistry) {
      if (t.id != kept && t.id != classicTheme.id && !seen.contains(t.id)) return t.id;
    }
    return null;
  }

  void _answered(String id, String answer) {
    final seen = PrefsService.getString(PrefsKeys.themeSeen, '').split(',').where((s) => s.isNotEmpty).toSet()..add(id);
    PrefsService.setString(PrefsKeys.themeSeen, seen.join(','));
    logEvent('theme', 'offered', {'theme': id, 'answer': answer});
    state = null;
  }

  void tryIt({String source = 'card'}) {
    final id = state;
    if (id == null) return;
    _answered(id, 'try');
    ref.read(themeTrialProvider.notifier).start(id, source: source);
  }

  /// Final for this theme; a dot on Settings → Display says where it is.
  void notNow() {
    final id = state;
    if (id == null) return;
    _answered(id, 'not_now');
    PrefsService.setBool(PrefsKeys.themeDot, true);
    ref.invalidate(themeDotProvider);
  }
}

/// The card may be up now: unlocked, proven stopped, nothing else asking
/// for the rider's attention. Moving off hides it until the next stop.
/// While an update's What's new is unread, that card is the offer.
final themeOfferShownProvider = Provider<String?>((ref) {
  final id = ref.watch(themeOfferProvider);
  if (id == null || ref.watch(whatsNewPendingProvider) != null) return null;
  // It used to come up over Settings and Apps too, with only the riding
  // and lock gates; the What's new card's home-only rule is the right one.
  return ref.watch(homeCalmProvider) ? id : null;
});

/// A dot on Settings → Display after "Not now", until the picker is opened.
final themeDotProvider = NotifierProvider<ThemeDot, bool>(ThemeDot.new);

class ThemeDot extends Notifier<bool> {
  @override
  bool build() => PrefsService.getBool(PrefsKeys.themeDot, false);

  void seen() {
    if (!state) return;
    PrefsService.setBool(PrefsKeys.themeDot, false);
    state = false;
  }
}

/// Where things moved, once after Keep (or again from Settings → Display):
/// generated from the two themes' host choices, so a new theme gets its
/// guide without writing one.
class ThemeGuide {
  const ThemeGuide({required this.theme, required this.hints, this.moved = false});
  final String theme;
  final List<String> hints;

  /// Told after an update moved something on the rider's own theme
  /// ([ThemeMoved]), not after a Keep.
  final bool moved;
}

final themeGuideProvider = NotifierProvider<ThemeGuideNotifier, ThemeGuide?>(ThemeGuideNotifier.new);

class ThemeGuideNotifier extends Notifier<ThemeGuide?> {
  @override
  ThemeGuide? build() {
    ref.listen(vehicleProvider.select((v) => v.locked || !v.provenStopped), (_, away) {
      if (away) state = null;
    });
    return null;
  }

  /// After a Keep from [from] to [to]: nothing when nothing moved.
  void afterKeep(String from, String to) => _show(to, hostChanges(from, to), replay: false);

  /// From Settings → Display: what differs from Classic.
  void replay() {
    final to = ref.read(storedThemeIdProvider);
    _show(to, hostChanges(classicTheme.id, to), replay: true);
  }

  void _show(String to, List<HostChange> changes, {required bool replay}) {
    logEvent('theme', 'guide', {'theme': to, 'changes': [for (final c in changes) c.name], 'replay': replay});
    if (changes.isEmpty) {
      state = null;
      return;
    }
    state = ThemeGuide(theme: to, hints: [for (final c in changes) hintFor(c, themeById(to).host)]);
  }

  void close() => state = null;
}

/// What moved on the rider's own theme in an update (`PrefsKeys.themeMoved`,
/// decided at start): Classic's quick controls left the right edge for a
/// pull from the top. Told once by the guide card; closed with Got it.
final themeMovedProvider = NotifierProvider<ThemeMoved, ThemeGuide?>(ThemeMoved.new);

class ThemeMoved extends Notifier<ThemeGuide?> {
  /// Classic's host choices until its quick controls moved to the top
  /// (0.4.0-beta.1 and before): what its riders knew.
  static const classicBefore = HostChoices(shade: ShadeStyle());

  @override
  ThemeGuide? build() {
    final id = PrefsService.getString(PrefsKeys.themeMoved, '');
    if (id != classicTheme.id) return null;
    final h = classicTheme.host;
    final changes = h.changesFrom(classicBefore);
    if (changes.isEmpty) return null;
    return ThemeGuide(theme: id, hints: [for (final c in changes) hintFor(c, h)], moved: true);
  }

  void seen() {
    final g = state;
    if (g == null) return;
    PrefsService.setString(PrefsKeys.themeMoved, '');
    logEvent('theme', 'guide', {'theme': g.theme, 'changes': [for (final c in classicTheme.host.changesFrom(classicBefore)) c.name], 'moved': true});
    state = null;
  }
}

/// The moved guide may be up now: the dash calm (as for What's new), no
/// update notes or theme card still waiting, and the rider still on that
/// theme. Moving off or a lock hides it until the next calm stop.
final themeMovedShownProvider = Provider<ThemeGuide?>((ref) {
  final g = ref.watch(themeMovedProvider);
  if (g == null || ref.watch(storedThemeIdProvider) != g.theme) return null;
  if (ref.watch(whatsNewPendingProvider) != null || ref.watch(themeOfferProvider) != null) return null;
  return ref.watch(homeCalmProvider) ? g : null;
});

/// One line per moved entry, from where the theme puts it.
String hintFor(HostChange c, HostChoices h) => switch (c) {
      HostChange.statusStrip => switch (h.statusStrip) {
          StripEdge.bottom =>
            'Status bar: along the bottom edge, with the clock, Apps and Settings. Turn signals and tell-tales stay at the top.',
          StripEdge.top => 'Status bar: back along the top edge.',
        },
      HostChange.quickControls => switch (h.quickControls) {
          QuickControlsPull.topPull when h.shade != null => 'Quick controls, Wi-Fi, Bluetooth and Updates: pull down from the top bar.',
          QuickControlsPull.topPull => 'Quick controls: pull down from the top bar.',
          QuickControlsPull.topRightPull => 'Quick controls: pull down from the right half of the top bar.',
          QuickControlsPull.rightEdge when h.shade != null =>
            'Quick controls, Wi-Fi, Bluetooth and Updates: swipe in from the right edge, or tap its handle.',
          QuickControlsPull.rightEdge => 'Quick controls: swipe in from the right edge, or tap its handle.',
        },
      HostChange.appsEntry => 'Apps: ${[
          if (h.appsEntry.contains(AppsEntry.swipeUp)) 'swipe up from the bottom edge',
          if (h.appsEntry.contains(AppsEntry.clusterKey)) 'the APPS key on the dash',
        ].join(', or ')}.',
      HostChange.nav => switch (h.nav) {
          NavPlacement.cluster => 'Navigation: the next turn shows on the dash, with its own close key.',
          NavPlacement.bar => 'Navigation: the next turn shows in a bar above the bottom strip.',
        },
    };
