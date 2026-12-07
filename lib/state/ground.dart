import 'package:flutter/widgets.dart' show Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme_pack/core_data.dart';
import '../themes/engine/theme_api.dart';
import '../themes/pack/pack_theme.dart';
import 'active_theme.dart';
import 'theme_choice.dart';
import 'theme_state.dart';

/// Bumped whenever a theme's grounds change, so the grounds are read again.
final groundsRevisionProvider = NotifierProvider<GroundsRevision, int>(GroundsRevision.new);

class GroundsRevision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

/// What lies under the cluster: the rider's own picture, else the theme's.
final groundProvider = Provider<BackgroundSpec>((ref) {
  ref.watch(groundsRevisionProvider);
  final skin = ref.watch(activeSkinProvider);
  return groundFor(skin, ref.watch(uiThemeProvider), ThemeChoice.groundsFor(skin.id));
});

/// What lies under the lock screen; null keeps the canvas's ink.
final lockGroundProvider = Provider<BackgroundSpec?>((ref) {
  ref.watch(groundsRevisionProvider);
  final skin = ref.watch(activeSkinProvider);
  return lockGroundFor(skin, ref.watch(uiThemeProvider), ThemeChoice.groundsFor(skin.id));
});

BackgroundSpec groundFor(DashSkin skin, DashPalette palette, Map<String, Object?> grounds) {
  if (skin.ownPicture) {
    final own = _picture(grounds['dash'], palette, {for (final r in skin.protectedRegions) r.id: r.rect});
    if (own != null) return own;
  }
  final choice = grounds['choice'];
  if (skin is PackTheme) return skin.groundIn(palette, choice is String ? choice : null);
  return skin.background(palette);
}

BackgroundSpec? lockGroundFor(DashSkin skin, DashPalette palette, Map<String, Object?> grounds) {
  if (skin.ownPicture) {
    final own = _picture(grounds['lock'], palette, {for (final r in PackCore.lockRegions) r.id: r.rect});
    if (own != null) return own;
  }
  return skin.lockBackground(palette);
}

/// A stored picture and its scrims; a scrim for a region the layout does
/// not have, or out of 0..1, is dropped.
ImageBackground? _picture(Object? raw, DashPalette palette, Map<String, Rect> regions) {
  if (raw is! Map || raw['file'] is! String) return null;
  // Checked under one side's palettes only: under the other it is not drawn.
  final side = raw['side'] ?? 'both';
  if (side != 'both' && (side == 'light') != palette.isLight) return null;
  final scrims = raw['scrims'];
  return ImageBackground(
    raw['file'] as String,
    ink: palette.ink,
    scrims: [
      if (scrims is Map)
        for (final MapEntry(:key, :value) in scrims.entries)
          if (regions[key] case final rect? when value is num && value >= 0 && value <= 1) ScrimRegion(rect, value.toDouble()),
    ],
  );
}
