import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../themes/engine/theme_api.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'theme_trial.dart';
import 'whats_new.dart';

/// A registered theme the rider has never been offered (`PrefsKeys.themeSeen`)
/// and does not use. One card, once, per theme an update brings.
final themeOfferProvider = NotifierProvider<ThemeOffer, String?>(ThemeOffer.new);

class ThemeOffer extends Notifier<String?> {
  /// Once per start, before anything of this run is stored: an install that
  /// has run before (it was counted, welcomed, or has a stored look) knows
  /// only Classic, so a theme an update brings is new to it; a fresh install
  /// has seen them all (no card: the themes are in Settings → Display).
  static void decideSeen() {
    if (PrefsService.has(PrefsKeys.themeSeen)) return;
    final ranBefore = PrefsService.getBool(PrefsKeys.usagePingCounted, false) ||
        PrefsService.getBool(PrefsKeys.accessWelcomed, false) ||
        PrefsService.has(PrefsKeys.theme) ||
        PrefsService.has(PrefsKeys.themeChoice);
    PrefsService.setString(PrefsKeys.themeSeen, ranBefore ? 'classic' : themeRegistry.map((t) => t.id).join(','));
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
  const ThemeGuide({required this.theme, required this.hints});
  final String theme;
  final List<String> hints;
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
