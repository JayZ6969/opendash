import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// The Motion themes' palettes. The mode accents, the fault red and the
/// warning are Apex's, already held apart for every colour vision and
/// readable on a near-black and a light grey ground; each theme changes the
/// ground's tint and brings its own colour ([DashTheme.brand]), which its art
/// wears in NORMAL.
DashTheme motionNight(String name, {required Color ink, required Color inkLift, required Color slate, required Color brand}) => DashTheme(
  name: name,
  ink: ink,
  inkLift: inkLift,
  bone: const Color(0xFFF2F2F2),
  ash: const Color(0xFF9A9A9A),
  slate: slate,
  eco: const Color(0xFF39D353),
  normal: const Color(0xFF5AA9FF),
  sport: const Color(0xFFFF6600),
  hyper: const Color(0xFFFF2EC4),
  charging: const Color(0xFF33C3F5),
  parked: const Color(0xFF8A8A8A),
  critical: const Color(0xFFFF3B30),
  warning: const Color(0xFFFFC53D),
  brand: brand,
  diyColor: DashTheme.diyNight,
);

DashTheme motionDay(String name, {required Color ink, required Color slate, required Color brand}) => DashTheme(
  name: name,
  ink: ink,
  inkLift: const Color(0xFFFFFFFF),
  bone: const Color(0xFF0D0D0D),
  ash: const Color(0xFF4B4B4B),
  slate: slate,
  eco: const Color(0xFF127534),
  normal: const Color(0xFF1858BD),
  sport: const Color(0xFFA54700),
  hyper: const Color(0xFFA6158F),
  charging: const Color(0xFF066991),
  parked: const Color(0xFF6A6A6A),
  critical: const Color(0xFFA80C24),
  warning: const Color(0xFF7A5C00),
  brand: brand,
  diyColor: DashTheme.diyDay,
);

/// A ground that warms toward the theme's colour at [toward], kept faint so
/// the captions hold their contrast on it.
BackgroundSpec motionGround(DashPalette p, {double amount = 0.10, Alignment begin = Alignment.topCenter, Alignment end = Alignment.bottomCenter}) {
  final brand = p.brand;
  if (brand == null) return BackgroundSpec.solid(p.ink);
  return BackgroundSpec.gradient([p.ink, p.ink, Color.lerp(p.ink, brand, amount)!], stops: const [0, 0.55, 1], begin: begin, end: end);
}
