import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/build_info.dart';
import '../services/prefs_service.dart';
import '../models/app_catalog.dart';
import 'apps_state.dart';
import 'catalog_state.dart';
import 'ota_state.dart';

/// The ids of apps Apps offers that the rider has not been shown yet and
/// does not have: what an update or a new catalogue added, or un-hid.
final newAppsProvider = NotifierProvider<NewAppsNotifier, Set<String>>(NewAppsNotifier.new);

class NewAppsNotifier extends Notifier<Set<String>> {
  Set<String> _stored() => {
        for (final id in PrefsService.getString(PrefsKeys.appsSeen, '').split(','))
          if (id.isNotEmpty) id,
      };

  @override
  Set<String> build() {
    final catalog = ref.watch(catalogProvider);
    final statuses = ref.watch(appManagerProvider);
    final beta = ref.watch(betaChannelProvider);
    // As if not installed: an app the rider has is shown whatever its entry
    // says, and says nothing of whether it was ever offered.
    final visible = {
      for (final a in catalog)
        if (a.shownWith(AppStatus.notInstalled, build: BuildInfo.number ?? 0, beta: beta)) a.id,
    };
    // Nothing was ever recorded: every app on offer now is old news.
    if (!PrefsService.has(PrefsKeys.appsSeen)) {
      PrefsService.setString(PrefsKeys.appsSeen, visible.join(','));
      return {};
    }
    final seen = _stored();
    return {
      for (final id in visible)
        if (!seen.contains(id) && !(statuses[id]?.present ?? false)) id,
    };
  }

  void seen(Iterable<String> ids) {
    final add = ids.toSet();
    if (add.isEmpty) return;
    PrefsService.setString(PrefsKeys.appsSeen, (_stored()..addAll(add)).join(','));
    state = state.difference(add);
  }
}
