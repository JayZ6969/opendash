import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_catalog.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'apps_state.dart';

const shortcutNone = 'none';

/// The apps the dashboard's shortcut key may open: what is opened with one
/// tap and nothing more (no passcode, nothing built in, nothing withheld),
/// the apps for the ride first.
final List<CatalogApp> shortcutChoices = [
  for (final ride in [true, false])
    for (final a in appCatalog)
      if (a.usableWhileRiding == ride && !a.passcode && !a.systemApp && !a.hiddenUnlessInstalled && !a.comingSoon) a,
];

final shortcutChoiceProvider = NotifierProvider<ShortcutChoice, String?>(ShortcutChoice.new);

/// What the rider chose in Settings → Display: an app id, [shortcutNone],
/// or null while never chosen.
class ShortcutChoice extends Notifier<String?> {
  @override
  String? build() {
    final stored = PrefsService.getString(PrefsKeys.shortcutKey, '');
    return stored == shortcutNone || shortcutChoices.any((a) => a.id == stored) ? stored : null;
  }

  void choose(String id) {
    logSettingsChange('shortcutKey', state, id);
    state = id;
    PrefsService.setString(PrefsKeys.shortcutKey, id);
  }
}

/// Never chosen: Maps where it is installed, else the first phone
/// projection that is, else Maps (the key then offers to get it). Not
/// stored, so it follows an install.
CatalogApp defaultShortcut(Map<String, AppStatus> status) {
  bool there(CatalogApp a) => status[a.id]?.present ?? false;
  final maps = appCatalog.firstWhere((a) => a.id == 'maps');
  if (there(maps)) return maps;
  for (final a in appCatalog) {
    if (a.projection && there(a)) return a;
  }
  return maps;
}

/// The app on the shortcut key; null when the rider chose none. Never
/// chosen, Classic shows none (its dash stays as riders know it; the key is
/// one choice away in Settings → Display) and other themes the default.
final shortcutAppProvider = Provider<CatalogApp?>((ref) {
  final chosen = ref.watch(shortcutChoiceProvider);
  if (chosen == shortcutNone) return null;
  if (chosen != null) return shortcutChoices.firstWhere((a) => a.id == chosen);
  if (ref.watch(activeSkinProvider.select((t) => t.id)) == classicTheme.id) return null;
  return ref.watch(appManagerProvider.select(defaultShortcut));
});
