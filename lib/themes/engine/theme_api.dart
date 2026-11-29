/// Everything a theme may use from core. A file under `lib/themes/<id>/`
/// imports this, Flutter and its own folder, nothing else
/// (`test/themes/theme_boundary_test.dart`): a theme cannot name a provider
/// or a notifier, so it cannot read past its model or send a command.
library;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart';

import '../../theme/dash_theme.dart';

export '../../models/vehicle_data.dart' show DriveMode;
export '../../theme/dash_theme.dart' show DashTheme, DashPalette;
export 'readouts.dart';

import 'readouts.dart';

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

  /// The charging screen, drawn the same way as the cluster, from
  /// [ClusterKit.charging] and the kit's parts. Null keeps core's own
  /// charging screen. Core keeps the charge logic, the charge-limit popup,
  /// the quick controls and every layer above.
  Widget? buildChargingFace(ClusterKit kit) => null;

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
/// validates a set ([validate]) and refuses one that conflicts. Every option
/// here is built; an option no theme needs yet is not declared.
class HostChoices {
  const HostChoices({
    this.statusStrip = StripEdge.top,
    this.quickControls = QuickControlsPull.rightEdge,
    this.appsEntry = const {AppsEntry.swipeUp},
    this.telltales = TelltaleAnchor.belowStatus,
    this.nav = NavPlacement.bar,
    this.lock = const LockStyle(),
  });

  final StripEdge statusStrip;
  final QuickControlsPull quickControls;
  final Set<AppsEntry> appsEntry;
  final TelltaleAnchor telltales;
  final NavPlacement nav;
  final LockStyle lock;

  /// Every reason this set cannot be used; empty when it can.
  List<String> validate() => [
        if (appsEntry.isEmpty) 'no way into Apps',
        // The band drops just under the status strip: tell-tales there would
        // be covered while it is open, and a tell-tale is never covered.
        if (quickControls == QuickControlsPull.topPull && telltales == TelltaleAnchor.belowStatus)
          'quick controls pulled from the top would cover the tell-tales under the status strip',
        // Nothing to pull from at the top, and the top corners are the turn
        // signals'; a pull up from the bottom strip would fight the swipe
        // into Apps that starts there.
        if (statusStrip == StripEdge.bottom && quickControls != QuickControlsPull.rightEdge)
          'quick controls pulled from the top need the status strip at the top',
        if (statusStrip == StripEdge.bottom && telltales == TelltaleAnchor.inStatus)
          'tell-tales in a bottom strip would sit at the edge furthest from the road',
      ];

  /// What a rider who knew [before] has to find again: the entries that moved.
  List<HostChange> changesFrom(HostChoices before) => [
        if (statusStrip != before.statusStrip) HostChange.statusStrip,
        if (quickControls != before.quickControls) HostChange.quickControls,
        if (!setEquals(appsEntry, before.appsEntry)) HostChange.appsEntry,
        if (nav != before.nav) HostChange.nav,
      ];
}

enum HostChange { statusStrip, quickControls, appsEntry, nav }

/// Which edge of the dashboard core's 72 px status strip lies along (clock
/// or tell-tales, connectivity, Apps and Settings on its right, vehicle
/// warnings on its left). The dashboard only: charging, the lock screen and
/// every full-screen page keep core's own layout, strip at the top.
enum StripEdge {
  top,

  /// Along the bottom edge. The top 72 px stay core's: the turn signals in
  /// the corners and the tell-tales from the left, where the rider looks.
  /// The cluster lives between the two; the nav bar and the toast lane sit
  /// right above the strip, the alert banner and call bar under the top
  /// band as before. A swipe up into Apps starts on the strip itself.
  bottom,
}

/// Where the quick controls (hazard, beam, brightness, settings, restart)
/// are pulled from.
enum QuickControlsPull {
  /// A handle on the right edge, the panel slides in from the right.
  rightEdge,

  /// A pull down from the status strip; the panel drops as a band over the
  /// top of the screen, clear of the middle.
  topPull,

  /// A pull down on the right half of the status strip; the right edge's
  /// panel drops right under the strip, clear of the right turn-signal
  /// corner, and leaves the tell-tales on the left in view.
  topRightPull,
}

enum AppsEntry {
  /// A swipe up from the bottom edge.
  swipeUp,

  /// A key the cluster places (`ClusterKit.appsKey`).
  clusterKey,
}

enum TelltaleAnchor {
  /// Under the status strip, from the left, as Classic.
  belowStatus,

  /// In the middle of the status strip, in the clock's place.
  inStatus,
}

enum NavPlacement {
  /// Core's bar above the bottom strip, as Classic.
  bar,

  /// The cluster draws the turn from the nav readout and places core's
  /// close key.
  cluster,
}

enum KeyShape { round, square }

/// The lock screen's look. The keypad's logic, layout bounds and timing are
/// core's.
class LockStyle {
  const LockStyle({this.keyShape = KeyShape.round, this.slantedSlots = false, this.fontFamily});
  final KeyShape keyShape;
  final bool slantedSlots;

  /// A bundled family for the key digits; null keeps Archivo. The clock and
  /// the rest of the lock screen keep core's type.
  final String? fontFamily;
}

/// What a cluster gets from core: ready-made parts it places. Each part
/// reads its own data, applies its own gates and logs its own taps.
abstract class ClusterKit {
  /// The live palette, eased between switches.
  DashPalette get palette;

  /// Classic's own gauges and panels, as they have always been.
  ClassicParts get classic;

  // Readouts. Each rebuilds on its own fields only: a 30 Hz speed change
  // rebuilds the hero and nothing else.
  Widget hero(Widget Function(BuildContext, HeroView) builder);
  Widget power(Widget Function(BuildContext, PowerView) builder);
  Widget mode(Widget Function(BuildContext, ModeView) builder);
  Widget battery(Widget Function(BuildContext, BatteryView) builder);
  Widget range(Widget Function(BuildContext, RangeView) builder);
  Widget clock(Widget Function(BuildContext, String) builder);
  Widget ride(Widget Function(BuildContext, RideView) builder);
  Widget nav(Widget Function(BuildContext, NavView) builder);
  Widget media(Widget Function(BuildContext, MediaView) builder);
  Widget motor(Widget Function(BuildContext, MotorView) builder);
  Widget today(Widget Function(BuildContext, TodayView) builder);
  Widget charging(Widget Function(BuildContext, ChargingView) builder);

  /// The last sessions, newest first.
  Widget chargeHistory(Widget Function(BuildContext, List<ChargeRow>) builder);

  /// How far core's alert banner and call bar reach below the top 72 px
  /// (the status strip, or the turn-signal band over a bottom strip; 0 when
  /// neither is up). They are drawn above the cluster; a theme
  /// moves or hides what would sit under them.
  Widget alertShift(Widget Function(BuildContext, double) builder);

  /// The live palette and the accent the dash wears now (mode, charging,
  /// parked, reverse).
  Widget look(Widget Function(BuildContext, DashPalette palette, Color accent) builder);

  // Controls. Core's gesture, gate, log and size floor around what the
  // theme draws or styles. None takes a callback from the theme.

  /// The theme draws the badge; a tap opens core's mode picker where a mode
  /// may change, and refuses with a reason where it may not.
  Widget modeBadge(Widget Function(BuildContext, ModeView, bool pickerOpen) draw);

  /// Core's mode picker, shown while the badge has it open. Rows are at
  /// least `DashTouch.min` tall; [size] is the room the theme gives it.
  Widget modePicker({required Size size, RowShape shape, ControlStyle? style});

  /// [child] resets the trip on a tap at a stop (core's confirmation).
  Widget tripReset(Widget child);

  /// The way into Apps, for a theme with `AppsEntry.clusterKey`; it is also
  /// the way back to a projection app when one can be resumed.
  Widget appsKey({Size size, ControlStyle? style});
  Widget mapsKey({Size size, ControlStyle? style});
  Widget settingsKey({Size size, ControlStyle? style});
  Widget trunkKey({Size size, ControlStyle? style});

  /// Previous, play / pause, next.
  Widget mediaTransport({double keySize, ControlStyle? style, ControlStyle? primary});

  /// Ends navigation, for a theme with `NavPlacement.cluster`.
  Widget navClose({Size size, ControlStyle? style});

  /// The turn's arrow, drawn by core from the instruction.
  Widget turnArrow(String instruction, {double size, Color? color, Color? hole});

  /// Swipeable pages in [size], turned by a swipe (on the move as well) or
  /// a tap on a dot. The dots sit in a row of `DashTouch.min` square cells
  /// at the foot, keyed `<id>-dot-<n>`; the theme draws each dot. The pages
  /// start on the first each time they are shown. Nothing on a page should
  /// take a tap but a kit control.
  Widget pages({required String id, required Size size, required List<Widget> children, required Widget Function(BuildContext, bool active) dot});

  /// [child] opens core's charge-limit popup, only on a charger that stops
  /// at the limit ([ChargingView.limit] not null).
  Widget chargeLimitKey(Widget child);
}

enum RowShape { rounded, slanted }

/// How a core control is drawn. Colours only from the theme's palette; the
/// control keeps its own size floor, gating and logging.
class ControlStyle {
  const ControlStyle({this.fill, this.foreground, this.radius = 16, this.border, this.fontFamily, this.labelSize = 24});
  final Color? fill;
  final Color? foreground;
  final double radius;
  final Color? border;

  /// A bundled family for the key's label; null keeps Archivo.
  final String? fontFamily;
  final double labelSize;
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
