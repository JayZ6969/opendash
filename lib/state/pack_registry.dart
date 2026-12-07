import 'package:flutter/painting.dart' show Alignment, Rect;

import '../theme/pack_colors.dart';
import '../theme_pack/core_data.dart';
import '../theme_pack/pack_format.dart';
import '../themes/engine/theme_api.dart';
import '../themes/pack/pack_theme.dart';
import '../themes/registry.dart';
import 'pack_store.dart';

/// Turns installed packs into themes, and keeps `installedThemes` in step.
abstract final class PackRegistry {
  /// Before anything reads a theme: every installed pack that is not set
  /// aside and whose files still match joins the themes.
  static void atBoot({PackStore? store}) {
    store ??= PackStore.atBoot();
    clear();
    if (store == null) return;
    store.tidy();
    for (final e in store.index()) {
      if (e.setAside) continue;
      if (load(store, e) case final t?) add(t);
    }
  }

  /// [e] as a theme; null when its files changed, or no longer parse.
  static PackTheme? load(PackStore store, StoredPack e) {
    final files = store.read(e);
    if (files == null) return null;
    final pack = parsePack(files.pack).pack;
    if (pack == null) return null;
    return fromPack(e.storedId, pack, files.pngPaths, files.scrims, origin: e.origin);
  }

  static void add(DashSkin skin) {
    installedThemes.removeWhere((t) => t.id == skin.id);
    installedThemes.add(skin);
  }

  static void drop(String id) => installedThemes.removeWhere((t) => t.id == id);

  static void clear() => installedThemes.clear();

  static const _alignments = {
    'topLeft': Alignment.topLeft,
    'topCenter': Alignment.topCenter,
    'topRight': Alignment.topRight,
    'centerLeft': Alignment.centerLeft,
    'center': Alignment.center,
    'centerRight': Alignment.centerRight,
    'bottomLeft': Alignment.bottomLeft,
    'bottomCenter': Alignment.bottomCenter,
    'bottomRight': Alignment.bottomRight,
  };

  /// A checked pack over Classic as a theme; null for any other kind of
  /// pack, or when a picture it names is not among [pngPaths]. [scrims] are
  /// the check's, keyed `classic.<region>` and `lock.<region>`.
  static PackTheme? fromPack(String storedId, Pack pack, Map<String, String> pngPaths, Map<String, double> scrims, {String origin = ''}) {
    if (pack.dash case PackBase(id: 'classic')) {
    } else {
      return null;
    }
    final base = classicTheme;
    BackgroundSpec? ground(PackGround g, PackPalette p, Map<String, Rect> regions, String prefix) => switch (g) {
          PackSolid(:final color) => BackgroundSpec.solid(p.colors.role(color) ?? p.colors.ink),
          PackGradient(:final colors, :final stops, :final begin, :final end) => BackgroundSpec.gradient(
              [for (final c in colors) p.colors.role(c) ?? p.colors.ink],
              stops: stops,
              begin: _alignments[begin] ?? Alignment.topCenter,
              end: _alignments[end] ?? Alignment.bottomCenter,
            ),
          PackImage(:final asset) => pngPaths[asset] == null
              ? null
              : ImageBackground(pngPaths[asset]!, ink: p.colors.ink, scrims: [
                  for (final MapEntry(:key, :value) in regions.entries)
                    if (scrims['$prefix.$key'] case final s? when s > 0) ScrimRegion(value, s),
                ]),
        };

    final dashRegions = {for (final r in base.protectedRegions) r.id: r.rect};
    final lockRegions = {for (final r in PackCore.lockRegions) r.id: r.rect};
    final grounds = <String, Map<String, BackgroundSpec>>{};
    for (final b in pack.backgrounds) {
      final byPalette = <String, BackgroundSpec>{};
      for (final p in pack.palettes) {
        final g = ground(p.light ? b.light : b.dark, p, dashRegions, 'classic');
        if (g == null) return null;
        byPalette[p.id] = g;
      }
      grounds[b.id] = byPalette;
    }
    final lockGrounds = <String, BackgroundSpec>{};
    if (pack.lock?.background case final b?) {
      for (final p in pack.palettes) {
        final g = ground(p.light ? b.light : b.dark, p, lockRegions, 'lock');
        if (g == null) return null;
        lockGrounds[p.id] = g;
      }
    }
    return PackTheme(
      id: storedId,
      name: pack.name,
      base: base,
      palettes: [for (final p in pack.palettes) PaletteSpec(p.id, dashThemeOf(p.id, p.colors))],
      grounds: grounds,
      backgroundNames: {for (final b in pack.backgrounds) b.id: b.name},
      lockGrounds: lockGrounds,
      credits: ThemeCredits(author: pack.credits.author, license: pack.credits.license, note: pack.credits.note),
      origin: origin,
    );
  }
}
