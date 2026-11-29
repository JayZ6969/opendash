import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../themes/engine/theme_api.dart' show StripEdge;
import 'active_theme.dart';
import 'overlay_state.dart';
import 'screen_state.dart';

/// The status strip lies along the bottom edge now: on the dashboard of a
/// theme that puts it there (`StripEdge.bottom`), with no full-screen page
/// over it. Charging, the lock screen and every page keep core's layout,
/// strip at the top.
final stripAtBottomProvider = Provider<bool>((ref) =>
    ref.watch(activeSkinProvider.select((t) => t.host.statusStrip == StripEdge.bottom)) &&
    ref.watch(screenStateProvider.select((s) => s == ScreenState.parked || s == ScreenState.ready || s == ScreenState.riding)) &&
    ref.watch(overlayTitleProvider) == null);
