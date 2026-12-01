import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'colors.dart';
import 'dash_theme.dart';
import 'tokens.dart';

/// The look of everything core opens over the screen and waits on: the
/// passcode gate, confirm cards, prompts. Core draws these over any theme,
/// so the rules come from the palette and hold for a theme not written yet
/// (`test/conformance/modal_contrast_test.dart`):
///   * the backdrop leaves what is under it at most [bleedCeiling] against
///     the backdrop itself, so a dashboard digit never reads through a key;
///   * a card's edge is [edgeFloor] against the backdrop, the WCAG floor for
///     the outline of a control, so a light card on a light dash is a card;
///   * a shadow lifts the card on a light palette, where an edge alone read
///     as a hairline (2026-12-01, Apex day).
abstract final class DashModal {
  static const bleedCeiling = 1.25;
  static const edgeFloor = 3.0;

  static Color scrim([DashPalette? p]) => (p ?? DashColors.current).ink.withValues(alpha: DashScrim.backdrop);

  /// The first step from the palette's slate towards its bone that stands
  /// [edgeFloor] off the backdrop at its lightest and its darkest.
  static Color edge([DashPalette? palette]) {
    final p = palette ?? DashColors.current;
    return _edges[p] ??= () {
      for (var i = 0; i <= 20; i++) {
        final c = Color.lerp(p.slate, p.bone, i / 20)!;
        if (backdropContrast(c, p) >= edgeFloor) return c;
      }
      return p.bone;
    }();
  }

  static final _edges = Expando<Color>();

  /// [c] against the backdrop over the palette's ground and over its text,
  /// whichever is closer.
  static double backdropContrast(Color c, DashPalette p) => math.min(
        contrastOf(c, blend(p.ink, p.ink)),
        contrastOf(c, blend(p.ink, p.bone)),
      );

  /// What [under] looks like through the backdrop of [p]'s ink.
  static Color blend(Color ink, Color under) => Color.alphaBlend(ink.withValues(alpha: DashScrim.backdrop), under);

  static double contrastOf(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  static List<BoxShadow> shadow([DashPalette? palette]) {
    final p = palette ?? DashColors.current;
    return [
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: p.isLight ? 0.22 : 0.5),
        blurRadius: 40,
        offset: const Offset(0, 12),
      ),
    ];
  }

  /// A card over the backdrop. [edgeColor] replaces the edge where the card
  /// says something by it (auto-park's red), and has to clear [edgeFloor]
  /// too.
  static BoxDecoration card({DashPalette? palette, Color? edgeColor, double radius = DashRadius.dialog}) {
    final p = palette ?? DashColors.current;
    return BoxDecoration(
      color: p.inkLift,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: edgeColor ?? edge(p), width: 1.5),
      boxShadow: shadow(p),
    );
  }
}
