import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// A theme pack drawn over a built-in layout (phase 2: Classic): the
/// layout, its regions and its host choices are the base's; the palettes,
/// the grounds and the name are the pack's. Built by core from a pack the
/// scooter checked.
class PackTheme extends DashSkin {
  const PackTheme({
    required this.id,
    required this.name,
    required this.base,
    required this.palettes,
    required this.grounds,
    this.backgroundNames = const {},
    this.lockGrounds = const {},
    this.credits,
    this.family,
    this.origin = '',
  });

  @override
  final String id;
  @override
  final String name;
  final DashSkin base;
  @override
  final List<PaletteSpec> palettes;

  /// Background id, then palette name: the ground under the cluster. The
  /// first background is the one shown until the rider picks another.
  final Map<String, Map<String, BackgroundSpec>> grounds;

  /// Each background's name, as the rider picks it.
  final Map<String, String> backgroundNames;

  /// Palette name: the ground under the lock screen.
  final Map<String, BackgroundSpec> lockGrounds;
  @override
  final ThemeCredits? credits;
  @override
  final ThemeFamily? family;

  /// Where it came from, as the grid says it: "Yours", or a source's name.
  final String origin;

  @override
  HostChoices get host => base.host;
  @override
  ThemeTour? get tour => base.tour;
  @override
  List<ProtectedRegion> get protectedRegions => base.protectedRegions;

  /// The ground under [p] for the background [choice], or the first.
  BackgroundSpec groundIn(DashPalette p, String? choice) {
    final byPalette = grounds[choice] ?? (grounds.isEmpty ? null : grounds.values.first);
    return byPalette?[p.name] ?? BackgroundSpec.solid(p.ink);
  }

  @override
  BackgroundSpec background(DashPalette p) => groundIn(p, null);
  @override
  BackgroundSpec? lockBackground(DashPalette p) => lockGrounds[p.name];
  @override
  Widget buildCluster(ClusterKit kit) => base.buildCluster(kit);
  @override
  Widget? buildChargingFace(ClusterKit kit) => base.buildChargingFace(kit);
  @override
  Widget? buildLockFace(LockKit kit) => base.buildLockFace(kit);
  @override
  CustomPainter? preview(DashPalette p) => base.preview(p);
}
