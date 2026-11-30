import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/catalog_format.dart';
import '../themes/engine/theme_api.dart';
import '../themes/registry.dart';
import 'active_theme.dart';
import 'catalog_state.dart';
import 'ota_state.dart';

/// What the catalogue says of one registered theme.
class ThemeState {
  const ThemeState({this.channel = 'stable', this.withdrawn = false, this.message = ''});

  /// `stable` or `beta`; anything else is a channel this build does not
  /// know, which nobody may pick ([themeRefusalProvider]).
  final String channel;

  /// Taken off: nobody may pick it, and whoever has it is moved to Classic.
  final bool withdrawn;

  /// What the rider is told when it is taken off; empty for the default.
  final String message;

  bool get beta => channel == 'beta';

  bool get channelKnown => channel == 'stable' || channel == 'beta';

  @override
  bool operator ==(Object other) =>
      other is ThemeState && other.channel == channel && other.withdrawn == withdrawn && other.message == message;
  @override
  int get hashCode => Object.hash(channel, withdrawn, message);
  @override
  String toString() => 'ThemeState($channel${withdrawn ? ', withdrawn' : ''}${message.isEmpty ? '' : ', "$message"'})';
}

/// Every registered theme's state, by id, from the catalogue in use. One the
/// catalogue leaves out is stable and not withdrawn; one it has on a channel
/// this build does not know keeps that channel and fails closed (a newer
/// channel is never taken for stable). A catalogue id this build has no
/// theme for is ignored. Classic is the fallback, so nothing the catalogue
/// says can take it away.
final themeStatesProvider = Provider<Map<String, ThemeState>>((ref) {
  final byId = {for (final e in ref.watch(catalogThemesProvider)) e['id']: e};
  return {
    for (final t in themeRegistry)
      t.id: switch (byId[t.id]) {
        final e? when t.id != classicTheme.id => ThemeState(
            channel: channelOk(e) ? (isBeta(e) ? 'beta' : 'stable') : '${e['channel']}',
            withdrawn: e['withdrawn'] == true,
            message: e['message'] is String ? e['message']! as String : '',
          ),
        _ => const ThemeState(),
      },
  };
});

/// Why [id] may not be picked now: `withdrawn`, `channel` (a beta theme for a
/// stable rider, or a channel this build does not know), or null when it
/// may. The rider's own theme is never off their channel: leaving beta
/// keeps it.
final themeRefusalProvider = Provider.family<String?, String>((ref, id) {
  final state = ref.watch(themeStatesProvider)[id];
  if (state == null) return null;
  if (state.withdrawn) return 'withdrawn';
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
