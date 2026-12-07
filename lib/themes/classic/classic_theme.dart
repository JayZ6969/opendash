import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';

/// The dash as it has always been: the dial in the middle, the mode ladder
/// on the left, the widget pages on the right, the trip strip along the
/// bottom.
class ClassicTheme extends DashSkin {
  const ClassicTheme();

  @override
  String get id => 'classic';

  @override
  String get name => 'Classic';

  // Grouped by appearance: the dark palettes first, then the light ones, so
  // the picker never scatters a light card among the darks.
  @override
  List<PaletteSpec> get palettes => const [
        PaletteSpec('dark', DashTheme.dark),
        PaletteSpec('midnight', DashTheme.midnight),
        PaletteSpec('ember', DashTheme.ember),
        PaletteSpec('carbon-gt', DashTheme.carbonGt),
        PaletteSpec('neon-pulse', DashTheme.neonPulse),
        PaletteSpec('emerald-stealth', DashTheme.emeraldStealth),
        PaletteSpec('crimson-track', DashTheme.crimsonTrack),
        PaletteSpec('light', DashTheme.light),
        PaletteSpec('glacier-light', DashTheme.glacierLight),
      ];

  // Core's quick shade pulled down from the top, as Apex's (owner,
  // 2026-11-30: one gesture to learn); in Archivo, rounded, the live accent,
  // as the rest of Classic. The tell-tales keep their row under the strip,
  // the clock its place: the shade hangs under that row.
  @override
  HostChoices get host => const HostChoices(
        quickControls: QuickControlsPull.topPull,
        shade: ShadeStyle(),
        // Between the state word and the nav bar, in the dial's opening: at
        // the bottom edge it sat on the trip reset.
        badge: BadgePlace(top: ClassicLayout.wordmarkTop + 26),
        // The way back to a projection app's slot, under the trunk: over the
        // dial it sat on the speed (owner, 2026-11-30). Core hides that
        // chip while this key is up.
        noticeAt: Offset(ClassicLayout.leftColumn, ClassicLayout.resumeTop),
      );

  @override
  ThemeTour get tour => const ThemeTour(
        panel: PanelPages(id: ClassicParts.widgetPagesId, names: ['battery', 'motor', 'trip'], trip: 2),
        mode: 'the ladder at the left',
        shortcutKey: true,
      );

  @override
  bool get ownPicture => true;

  @override
  List<ProtectedRegion> get protectedRegions => const [
        ProtectedRegion('speed', Rect.fromLTWH(ClassicLayout.dialLeft, ClassicLayout.dialTop, 680, 560), kind: RegionKind.gauge),
        ProtectedRegion('mode-ladder', Rect.fromLTWH(ClassicLayout.leftColumn, 120, 200, 360), kind: RegionKind.accentText),
        ProtectedRegion('widget-pages', Rect.fromLTWH(ClassicLayout.panelLeft, ClassicLayout.panelTop, 300, 560)),
        ProtectedRegion('trip-strip', Rect.fromLTWH(0, 668, 1280, 100)),
      ];

  @override
  Widget buildCluster(ClusterKit kit) => Stack(
        children: [
          Positioned(left: ClassicLayout.dialLeft, top: ClassicLayout.dialTop, child: kit.classic.speedDial()),
          Positioned(
            left: ClassicLayout.dialLeft,
            width: ClassicLayout.dialWidth,
            top: ClassicLayout.powerBarTop,
            child: kit.classic.powerBar(),
          ),
          Positioned(
            left: ClassicLayout.dialLeft,
            width: ClassicLayout.dialWidth,
            top: ClassicLayout.wordmarkTop,
            child: kit.classic.stateWordmark(),
          ),
          Positioned(left: ClassicLayout.leftColumn, bottom: 768 - ClassicLayout.ladderBottom, child: kit.classic.modeLadder()),
          // The rider's shortcut, in the ladder's column under it: the
          // outermost left target, nearest the left thumb, above the nav
          // bar, and the trunk beside it. It stays put when the trunk hides
          // on the move (the trunk is last); with no shortcut chosen, the
          // trunk takes the column.
          Positioned(left: ClassicLayout.shortcutLeft, top: ClassicLayout.trunkTop, child: kit.classic.leftKeys(gap: ClassicLayout.trunkLeft - ClassicLayout.shortcutLeft - ClassicLayout.keyWidth)),
          // The way back to a projection app. Below the boot button, in the
          // open space above the trip strip, so it does not move when the
          // boot button hides on the move.
          Positioned(left: ClassicLayout.leftColumn, top: ClassicLayout.resumeTop, child: kit.classic.resumeProjection()),
          Positioned(left: ClassicLayout.panelLeft, top: ClassicLayout.panelTop, child: kit.classic.widgetPages()),
          Positioned(left: 0, right: 0, bottom: 0, child: kit.classic.tripStrip()),
        ],
      );
}

/// Classic's positions on the 1280x768 canvas. `test/themes/classic_test.dart`
/// holds them to the widgets they place.
abstract final class ClassicLayout {
  static const dialLeft = 300.0;
  static const dialTop = 90.0;
  static const dialWidth = 680.0;

  /// The dial's centre (340) plus 118: under the needle hub.
  static const powerBarTop = dialTop + 340 + 118;

  /// Below the power bar, inside the dial's bottom opening.
  static const wordmarkTop = 588.0;

  static const leftColumn = 72.0;
  static const ladderBottom = 480.0;

  /// Under the mode ladder, clear of the nav bar and the toast lane.
  static const trunkTop = 492.0;

  /// Under the trunk, in the open space above the trip strip: the way back
  /// to a projection app, or to What's new.
  static const resumeTop = trunkTop + 120;

  /// The shortcut key and the trunk are twins, this wide: the two and the
  /// 12 px between them fill the column to the dial's box.
  static const keyWidth = 108.0;

  /// The shortcut key in the ladder's column, 120 px clear of the dial.
  static const shortcutLeft = leftColumn;

  /// 12 px right of the shortcut key, ending at the dial's box.
  static const trunkLeft = shortcutLeft + keyWidth + 12;

  static const panelLeft = 960.0;
  static const panelTop = 100.0;
}
