/// Everything a theme may use from core. A file under `lib/themes/<id>/`
/// imports this, Flutter and its own folder, nothing else
/// (`test/themes/theme_boundary_test.dart`): a theme cannot name a provider
/// or a notifier, so it cannot read past its model or send a command.
library;

import 'package:flutter/widgets.dart';

import '../../theme/dash_theme.dart';

export '../../theme/dash_theme.dart' show DashTheme, DashPalette;

/// A whole look, compiled into the app and listed in `themeRegistry`.
abstract class DashSkin {
  const DashSkin();

  /// Stable: it is stored, and sent in the weekly usage ping.
  String get id;
  String get name;
  ThemeCredits? get credits => null;

  /// The first dark one is the default night palette, the first light one
  /// the default day palette. A theme with no light palette does not switch
  /// by time of day.
  List<PaletteSpec> get palettes;

  HostChoices get host => const HostChoices();

  BackgroundSpec background(DashPalette p) => BackgroundSpec.solid(p.ink);

  /// Where the cluster's text, digits and gauges sit, in design pixels: what
  /// a background has to stay readable under.
  List<ProtectedRegion> get protectedRegions;

  /// The riding and parked dashboard. Drawn over core's background and under
  /// core's host layer (status strip, tell-tales, nav bar, entry zones) and
  /// every safety layer. Must not paint an opaque ground over the canvas.
  Widget buildCluster(ClusterKit kit);

  PaletteSpec? palette(String id) {
    for (final p in palettes) {
      if (p.id == id) return p;
    }
    return null;
  }

  PaletteSpec get defaultNight => palettes.firstWhere((p) => !p.palette.isLight, orElse: () => palettes.first);
  PaletteSpec? get defaultDay {
    for (final p in palettes) {
      if (p.palette.isLight) return p;
    }
    return null;
  }

  bool get hasDay => defaultDay != null;
}

class PaletteSpec {
  const PaletteSpec(this.id, this.palette);

  /// Stable within its theme; stored.
  final String id;
  final DashPalette palette;
}

class ThemeCredits {
  const ThemeCredits({required this.author, required this.license, this.note});
  final String author;
  final String license;
  final String? note;
}

/// A rect a theme keeps legible, and what is drawn there.
class ProtectedRegion {
  const ProtectedRegion(this.id, this.rect, {this.kind = RegionKind.text});
  final String id;
  final Rect rect;
  final RegionKind kind;
}

enum RegionKind {
  /// Read as words or digits: 7:1 against the ground.
  text,

  /// Arcs, segments, icons: 3:1.
  gauge,
}

/// What core paints under the cluster.
sealed class BackgroundSpec {
  const BackgroundSpec();
  const factory BackgroundSpec.solid(Color color) = SolidBackground;
  const factory BackgroundSpec.gradient(List<Color> colors, {List<double>? stops, Alignment begin, Alignment end}) =
      GradientBackground;
}

class SolidBackground extends BackgroundSpec {
  const SolidBackground(this.color);
  final Color color;
}

class GradientBackground extends BackgroundSpec {
  const GradientBackground(this.colors, {this.stops, this.begin = Alignment.topCenter, this.end = Alignment.bottomCenter});
  final List<Color> colors;
  final List<double>? stops;
  final Alignment begin;
  final Alignment end;
}

/// A rider's picture. Declared so the layer, the stored overrides and the
/// pixel contrast test already have a place for it; not built
/// (`docs/design/theme-engine.md`, "The image background, later").
class ImageBackground extends BackgroundSpec {
  const ImageBackground(this.path);
  final String path;
}

/// Where core puts the parts every theme shares. Data, never code: core
/// validates a set ([validate]) and refuses one that conflicts.
class HostChoices {
  const HostChoices({
    this.statusStrip = StripEdge.top,
    this.quickControls = QuickControlsPull.rightEdge,
    this.appsEntry = const {AppsEntry.swipeUp},
    this.navBar = NavBarEdge.top,
    this.lock = const LockStyle(),
  });

  final StripEdge statusStrip;
  final QuickControlsPull quickControls;
  final Set<AppsEntry> appsEntry;
  final NavBarEdge navBar;
  final LockStyle lock;

  /// Every reason this set cannot be used; empty when it can.
  List<String> validate() => [
        if (appsEntry.isEmpty) 'no way into Apps',
        if (quickControls == QuickControlsPull.topPull && statusStrip == StripEdge.top && navBar == NavBarEdge.top)
          'quick controls, status strip and nav bar all on the top edge',
        if (appsEntry.contains(AppsEntry.swipeUp) && statusStrip == StripEdge.bottom) 'Apps swipe-up starts on the status strip',
        if (appsEntry.contains(AppsEntry.swipeUp) && navBar == NavBarEdge.bottom) 'Apps swipe-up starts on the nav bar',
        if (appsEntry.contains(AppsEntry.swipeSide) && quickControls == QuickControlsPull.rightEdge)
          'Apps side swipe and quick controls both pull from the right edge',
        if (quickControls == QuickControlsPull.rightEdge && navBar == NavBarEdge.right) 'quick controls pull over the nav bar',
      ];
}

enum StripEdge { top, bottom }

enum QuickControlsPull { rightEdge, topRightPull, topPull }

enum AppsEntry { swipeUp, swipeSide, clusterKey }

enum NavBarEdge { top, bottom, left, right }

enum KeyShape { round, square }

/// The lock screen's look. The keypad's logic, layout bounds and timing are
/// core's.
class LockStyle {
  const LockStyle({this.keyShape = KeyShape.round, this.slantedSlots = false, this.fontFamily});
  final KeyShape keyShape;
  final bool slantedSlots;

  /// A bundled family for the clock and the digits; null keeps Archivo.
  final String? fontFamily;
}

/// What a cluster gets from core: ready-made parts it places. Each part
/// reads its own data, applies its own gates and logs its own taps.
abstract class ClusterKit {
  /// The live palette, eased between switches.
  DashPalette get palette;

  /// Classic's own gauges and panels, as they have always been.
  ClassicParts get classic;
}

/// Classic's parts. Core widgets: Classic places them, nothing more.
abstract class ClassicParts {
  Widget speedDial();
  Widget powerBar();
  Widget stateWordmark();
  Widget modeLadder();
  Widget trunk();
  Widget resumeProjection();
  Widget widgetPages();
  Widget tripStrip();
}
