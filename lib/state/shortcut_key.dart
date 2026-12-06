import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_catalog.dart';
import '../services/analytics_logger.dart';
import '../services/build_info.dart';
import '../services/prefs_service.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'apps_state.dart';
import 'catalog_state.dart';
import 'ota_state.dart';

const shortcutNone = 'none';

/// Not an app: the key locks the scooter on a second tap ([ShortcutLock]).
const shortcutLock = 'lock';

/// The apps the dashboard's shortcut key may open: what is opened with one
/// tap and nothing more (no passcode, nothing built in), and what Apps would
/// show this rider ([CatalogApp.shownWith]), the apps for the ride first.
List<CatalogApp> shortcutChoicesFor(List<CatalogApp> catalog, Map<String, AppStatus> status, {required bool beta}) => [
      for (final ride in [true, false])
        for (final a in catalog)
          if (a.usableWhileRiding == ride &&
              !a.passcode &&
              !a.systemApp &&
              !a.comingSoon &&
              a.shownWith(status[a.id], build: BuildInfo.number ?? 0, beta: beta))
            a,
    ];

/// [shortcutChoicesFor] the catalogue in use and what is installed.
final shortcutChoicesProvider = Provider<List<CatalogApp>>(
    (ref) => shortcutChoicesFor(ref.watch(catalogProvider), ref.watch(appManagerProvider), beta: ref.watch(betaChannelProvider)));

final shortcutChoiceProvider = NotifierProvider<ShortcutChoice, String?>(ShortcutChoice.new);

/// What the rider chose in Settings → Display: an app id, [shortcutLock],
/// [shortcutNone], or null while never chosen.
class ShortcutChoice extends Notifier<String?> {
  @override
  String? build() {
    final stored = PrefsService.getString(PrefsKeys.shortcutKey, '');
    return stored == shortcutNone || stored == shortcutLock || ref.watch(shortcutChoicesProvider).any((a) => a.id == stored) ? stored : null;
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

/// The app on the shortcut key; null when the rider chose none or Lock. Never
/// chosen, Classic shows none (its dash stays as riders know it; the key is
/// one choice away in Settings → Display) and other themes the default.
final shortcutAppProvider = Provider<CatalogApp?>((ref) {
  final chosen = ref.watch(shortcutChoiceProvider);
  if (chosen == shortcutNone || chosen == shortcutLock) return null;
  if (chosen != null) return ref.watch(shortcutChoicesProvider).where((a) => a.id == chosen).firstOrNull;
  if (ref.watch(activeSkinProvider.select((t) => t.id)) == classicTheme.id) return null;
  return ref.watch(appManagerProvider.select(defaultShortcut));
});

final shortcutIsLockProvider = Provider<bool>((ref) => ref.watch(shortcutChoiceProvider) == shortcutLock);

/// The way back to an app is on the shortcut key when that key is the app's
/// own and the theme draws it: the Apps key and the "Back to" chip then stay
/// as they are, rather than a second key naming the same app (2026-12-05,
/// Apex showed Android Auto twice side by side).
final wayBackOnShortcutProvider = Provider<bool>((ref) {
  final resume = ref.watch(projectionResumeProvider);
  final shortcut = ref.watch(shortcutAppProvider);
  return resume != null && shortcut != null && resume.id == shortcut.id && (ref.watch(activeSkinProvider.select((t) => t.tour?.shortcutKey)) ?? false);
});
