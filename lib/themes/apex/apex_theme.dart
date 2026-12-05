// Apex: an orange-on-black race face. The look is Apex, a theme by
// Hrishikesh (Samarth Technologies) for another Ola dash project, released
// under the MIT License. This Flutter port, by hrishiuttekar, came to
// OpenDash as a pull request and is part of OpenDash, under its GPL-3.0;
// the MIT original is credited in Settings > Licences.
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'apex_preview.dart';
import 'apex_charging.dart';
import 'apex_lock.dart';
import 'apex_pages.dart';
import 'apex_parts.dart';

class ApexTheme extends DashSkin {
  const ApexTheme();

  @override
  String get id => 'apex';

  @override
  String get name => 'Apex';

  @override
  ThemeCredits get credits => const ThemeCredits(
        author: 'hrishiuttekar',
        license: 'GPL-3.0',
        note: 'After Apex by Hrishikesh (Samarth Technologies), MIT. Barlow Condensed by The Barlow Project Authors, SIL Open Font License 1.1.',
      );

  /// Matte black with hot safety orange. HYPER is a hot magenta: Apex's
  /// crimson was the fault red to a rider with tritanopia (ΔE 0.5).
  /// CHARGING is Apex's regen cyan.
  static const night = DashTheme(
    name: 'Apex',
    ink: Color(0xFF0A0A0A),
    inkLift: Color(0xFF161616),
    bone: Color(0xFFF2F2F2),
    ash: Color(0xFF9A9A9A),
    slate: Color(0xFF262626),
    eco: Color(0xFF39D353),
    normal: Color(0xFF5AA9FF),
    sport: Color(0xFFFF6600),
    hyper: Color(0xFFFF2EC4),
    charging: Color(0xFF33C3F5),
    parked: Color(0xFF8A8A8A),
    critical: Color(0xFFFF3B30),
    warning: Color(0xFFFFC53D),
    brand: brand,
  );

  /// The same face by day: ink on light grey with white cells, each role
  /// darkened from the night's until it reads at 4.5:1 or better on the
  /// ground (the night's colours are 2-3:1 on it), and an accent still
  /// clears 4.5 measured on the frame over the gradient. The fault red is a
  /// deep crimson so the darker SPORT orange stays apart from it under
  /// deuteranopia; the warning is a mustard, so a reverse R is not taken for
  /// the orange P.
  static const day = DashTheme(
    name: 'Apex Light',
    ink: Color(0xFFF2F2F2),
    inkLift: Color(0xFFFFFFFF),
    bone: Color(0xFF0D0D0D),
    ash: Color(0xFF4B4B4B),
    slate: Color(0xFFD4D4D4),
    eco: Color(0xFF127534),
    normal: Color(0xFF1858BD),
    sport: Color(0xFFA54700),
    hyper: Color(0xFFA6158F),
    charging: Color(0xFF066991),
    parked: Color(0xFF6A6A6A),
    critical: Color(0xFFA80C24),
    warning: Color(0xFF7A5C00),
    brand: brandDay,
  );

  /// Apex's own orange: the slash, the P, the band's upper segments. Its own
  /// colour, not the SPORT accent, so a rider's SPORT accent never recolours
  /// the face.
  static const brand = Color(0xFFFF6600);

  /// [brand] on a light ground, where #FF6600 is under 3:1: a burnt orange
  /// that carries the titles and the P as text.
  static const brandDay = Color(0xFFA54700);

  /// The palette's own (eased between night and day), else by its ground.
  static Color brandIn(DashPalette p) => p.brand ?? (p.isLight ? brandDay : brand);

  @override
  List<PaletteSpec> get palettes => const [PaletteSpec('apex', night), PaletteSpec('apex-light', day)];

  @override
  HostChoices get host => const HostChoices(
        quickControls: QuickControlsPull.topPull,
        appsEntry: {AppsEntry.swipeUp, AppsEntry.clusterKey},
        settingsKey: true,
        telltales: TelltaleAnchor.statusLeft,
        nav: NavPlacement.cluster,
        lock: LockStyle(
          keyShape: KeyShape.square,
          slantedSlots: true,
          fontFamily: ApexType.family,
          faceLeft: ApexLayout.left,
          accent: PaletteRole.brand,
          buttonRadius: 4,
          filledButtons: true,
          upperCase: true,
          emergencyHeight: 64,
        ),
        settings: SettingsStyle(
          fontFamily: ApexType.family,
          upperCase: true,
          accent: PaletteRole.brand,
          header: PaletteRole.brand,
          radius: 4,
          slanted: true,
          filled: true,
        ),
        shade: ShadeStyle(radius: 4, fontFamily: ApexType.family, accent: PaletteRole.brand),
        // In the open column right of the hero, under the band and above
        // the hero's caption.
        volume: VolumeLook(style: VolumeStyle.meter, at: Offset(676, 172), fontFamily: ApexType.family, accent: PaletteRole.brand, onCharging: true),
        // In the middle of the band's caption row: the bottom edge is the
        // row of keys.
        badge: BadgePlace(top: ApexLayout.bandTop + 54, onCharging: true),
        // Left of the hero, which reads one glyph (0 or P) at a stop: the
        // centre had under a pixel between the band and the numeral.
        noticeAt: Offset(ApexLayout.left, ApexLayout.heroTop + 40),
        // Under PWR in the left column, over the hero's empty top: the
        // toast lane at the bottom lay on the media and app keys.
        messageAt: MessagePlace(top: ApexLayout.bandTop + 88, centerX: ApexLayout.left + ApexLayout.leftWidth / 2),
      );

  @override
  ThemeTour get tour => const ThemeTour(
        panel: PanelPages(id: apexPanelId, names: ['battery', 'performance', 'today'], trip: 2),
        mode: 'the badge',
        shortcutKey: true,
      );

  @override
  List<ProtectedRegion> get protectedRegions => const [
        ProtectedRegion('power', Rect.fromLTWH(ApexLayout.left, ApexLayout.bandTop, 1194, 76), kind: RegionKind.gauge),
        ProtectedRegion('hero', Rect.fromLTWH(20, ApexLayout.heroTop, 620, ApexLayout.heroHeight)),
        ProtectedRegion('mode', Rect.fromLTWH(ApexLayout.right, ApexLayout.badgeTop, ApexLayout.rightWidth, ApexLayout.badgeHeight)),
        ProtectedRegion('panel', Rect.fromLTWH(ApexLayout.right, ApexLayout.panelTop, ApexLayout.rightWidth, ApexLayout.pagesHeight)),
        ProtectedRegion('card', Rect.fromLTWH(ApexLayout.left, ApexLayout.cardTop, ApexLayout.leftWidth, ApexLayout.cardHeight)),
      ];

  @override
  Widget buildCluster(ClusterKit kit) => _ApexCluster(kit);

  /// The same face while charging: the band is the battery filling, the
  /// hero the charge, the card when it will be done.
  @override
  Widget buildChargingFace(ClusterKit kit) => ApexChargingFace(kit);

  @override
  Widget buildLockFace(LockKit kit) => ApexLockFace(kit);

  @override
  CustomPainter preview(DashPalette p) => ApexPreview(p);
}

/// Positions on the 1280x768 canvas, under core's 72 px status strip.
abstract final class ApexLayout {
  static const left = 40.0;
  static const leftWidth = 720.0;
  static const right = 820.0;
  static const rightWidth = 420.0;

  /// Below the quick-controls band when it is pulled down (72 + 112), so the
  /// band covers the power segments and never the speed.
  static const bandTop = 84.0;
  static const heroTop = 188.0;
  static const heroHeight = 300.0;
  static const badgeTop = 188.0;
  static const badgeHeight = 96.0;
  static const panelTop = 296.0;

  /// The pages, then a row of page dots in 80 px cells under them.
  static const panelHeight = 344.0;
  static const pagesHeight = 264.0;
  static const slashTop = 502.0;
  static const cardTop = 528.0;
  static const cardHeight = 100.0;
  static const rowTop = 648.0;
  static const rowHeight = 96.0;
}

class _ApexCluster extends StatelessWidget {
  const _ApexCluster(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return Stack(
      children: [
        // Under an alert banner or a ringing call the band gives way: what
        // the alert says matters more than the power reading.
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.bandTop,
          child: kit.alertShift((context, shift) => AnimatedOpacity(
                opacity: shift > 0 ? 0 : 1,
                duration: const Duration(milliseconds: 150),
                child: RepaintBoundary(child: _PowerBand(kit)),
              )),
        ),
        Positioned(left: 20, top: ApexLayout.heroTop, width: 620, height: ApexLayout.heroHeight, child: RepaintBoundary(child: _Hero(kit))),
        Positioned(left: 652, top: ApexLayout.heroTop + 190, width: 160, child: RepaintBoundary(child: _HeroCaption(kit))),
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.slashTop,
          width: ApexLayout.leftWidth,
          height: 14,
          child: Slant(key: const ValueKey('apex-slash'), color: ApexTheme.brandIn(p)),
        ),
        Positioned(
          left: ApexLayout.left,
          top: ApexLayout.cardTop,
          width: ApexLayout.leftWidth,
          height: ApexLayout.cardHeight,
          child: RepaintBoundary(child: kit.nav((context, n) => apexSwitch(child: n.active ? _NavCard(kit, n) : _StatsCard(kit)))),
        ),
        Positioned(
          left: ApexLayout.right,
          top: ApexLayout.badgeTop,
          width: ApexLayout.rightWidth,
          height: ApexLayout.badgeHeight,
          child: kit.modeBadge((context, m, open) => _Badge(m, open, p)),
        ),
        Positioned(
          left: ApexLayout.right,
          top: ApexLayout.panelTop,
          width: ApexLayout.rightWidth,
          height: ApexLayout.panelHeight,
          child: apexRidePages(kit),
        ),
        // Over the battery panel while open, as Apex's picker was.
        Positioned(
          left: ApexLayout.right,
          top: ApexLayout.panelTop,
          child: kit.modePicker(
            size: const Size(ApexLayout.rightWidth, ApexLayout.panelHeight),
            shape: RowShape.slanted,
            style: const ControlStyle(radius: 4, fontFamily: ApexType.family),
          ),
        ),
        Positioned(left: ApexLayout.left, top: ApexLayout.rowTop, height: ApexLayout.rowHeight, child: ApexBottomRow(kit)),
      ],
    );
  }
}

const _segments = 30;
const _segment = 34.0;
const _gap = 6.0;
const _bandWidth = _segments * _segment + (_segments - 1) * _gap;

/// Power out fills left to right: white, then orange, then red at the top of
/// what this scooter has reported. Regen fills in the charging cyan under
/// its own word, so the state never rests on colour alone.
class _PowerBand extends StatelessWidget {
  const _PowerBand(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.power((context, pw) {
        final p = kit.palette;
        final lit = (pw.fraction.abs() * _segments).round();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentBar(
              key: const ValueKey('apex-power'),
              colors: [
                for (var i = 0; i < _segments; i++)
                  i >= lit
                      ? p.slate
                      : pw.fraction < 0
                          ? p.charging
                          : i >= 26
                              ? p.critical
                              : i >= 18
                                  ? ApexTheme.brandIn(p)
                                  : p.bone,
              ],
              segment: _segment,
              gap: _gap,
              height: 40,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: _bandWidth,
              child: Row(
                children: [
                  // Core's connection badge sits in the middle of this row.
                  Text(pw.regen ? 'REGEN' : pw.limited ? 'LIMIT' : 'PWR',
                      key: const ValueKey('apex-power-label'),
                      style: ApexType.style(26, pw.regen ? p.charging : pw.limited ? p.warning : p.ash, spacing: 2)),
                  const Spacer(),
                  Text('${pw.kw.abs().toStringAsFixed(1)} KW', key: const ValueKey('apex-power-value'), style: ApexType.style(28, p.bone, spacing: 1)),
                ],
              ),
            ),
          ],
        );
      });
}

/// The speed, or P, R, H. A new speed is drawn on the next frame: only the
/// hero's kind cross-fades, never the number.
class _Hero extends StatelessWidget {
  const _Hero(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.hero((context, h) {
        final p = kit.palette;
        final color = switch (h.kind) {
          HeroKind.reverse => p.warning,
          HeroKind.park => ApexTheme.brandIn(p),
          _ => h.stale ? p.ash : p.bone,
        };
        return apexSwitch(
          rise: 0,
          scale: 0.9,
          alignment: Alignment.centerRight,
          child: FittedBox(
            key: ValueKey('apex-hero-${h.kind.name}'),
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(h.text, key: const ValueKey('apex-hero'), style: ApexType.style(300, color, spacing: -4)),
          ),
        );
      });
}

class _HeroCaption extends StatelessWidget {
  const _HeroCaption(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.look((context, p, accent) => kit.hero((context, h) {
            final wordColor = switch (h.word) {
              StateWord.reverse || StateWord.noData => p.warning,
              StateWord.cruise => p.eco,
              StateWord.parkAssist => p.normal,
              StateWord.parked || null => p.ash,
              StateWord.ready || StateWord.hillHold => accent,
            };
            return Column(
              key: const ValueKey('apex-caption'),
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (h.kind == HeroKind.speed) Text(h.unit, style: ApexType.style(36, p.ash, spacing: 3)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 60,
                  child: h.wordText == null
                      ? null
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: Text(h.wordText!.replaceFirst(' ', '\n'), style: ApexType.style(28, wordColor, spacing: 3)),
                        ),
                ),
              ],
            );
          }));
}

class _Badge extends StatelessWidget {
  const _Badge(this.m, this.open, this.p);
  final ModeView m;
  final bool open;
  final DashPalette p;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: m.colorIn(p)),
        duration: const Duration(milliseconds: 250),
        builder: (context, c, _) => Slant(
          color: c ?? m.colorIn(p),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(m.label, key: const ValueKey('apex-mode-label'), style: ApexType.style(64, p.ink, spacing: 4)),
              ),
            ),
          ),
        ),
      );
}

/// The trip or this ride (a tap switches; the mark at a stop resets the
/// trip), the odometer, and battery and range while the panel is off its
/// battery page.
class _StatsCard extends StatelessWidget {
  const _StatsCard(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    Widget cell(Widget child) => Expanded(child: Align(alignment: Alignment.centerLeft, child: child));
    return ApexCell(
      key: const ValueKey('apex-stats'),
      palette: p,
      height: ApexLayout.cardHeight,
      child: Row(
        children: [
          cell(kit.trip((context, t, tap, reset) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: tap(Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      child: ApexReadout(
                        label: '${t.ride ? 'THIS RIDE' : 'TRIP'} ${t.distanceUnit}',
                        value: t.text,
                        color: t.value == null ? p.ash : null,
                        valueKey: const ValueKey('apex-trip'),
                        palette: p,
                      ),
                    )),
                  ),
                  if (reset != null) reset(Icon(Icons.refresh_rounded, key: const ValueKey('apex-trip-reset-mark'), size: 28, color: ApexTheme.brandIn(p))),
                ],
              ))),
          cell(kit.ride((context, r) => ApexReadout(label: 'ODO ${r.distanceUnit}', value: r.odo ?? '—', color: r.odo == null || r.odoSeen ? p.ash : null, palette: p))),
          kit.batteryAside((context, a) => a.shown ? _BatteryAside(a, p) : const SizedBox.shrink()),
        ],
      ),
    );
  }
}

class _BatteryAside extends StatelessWidget {
  const _BatteryAside(this.a, this.p);
  final BatteryAsideView a;
  final DashPalette p;

  @override
  Widget build(BuildContext context) => Column(
        key: const ValueKey('apex-battery-aside'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BATTERY · ${a.range.word}', maxLines: 1, style: ApexType.style(20, p.ash, spacing: 2)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(a.socText, style: ApexType.style(40, a.socColorIn(p))),
              Text(' · ', style: ApexType.style(40, p.ash)),
              Text(a.rangeText, style: ApexType.style(40, a.rangeColorIn(p))),
              const SizedBox(width: 4),
              Text(a.range.unit, style: ApexType.style(20, p.ash)),
            ],
          ),
        ],
      );
}

/// The turn, right under the speed, while navigation runs.
class _NavCard extends StatelessWidget {
  const _NavCard(this.kit, this.n);
  final ClusterKit kit;
  final NavView n;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return ApexCell(
      key: const ValueKey('apex-nav'),
      palette: p,
      accent: ApexTheme.brandIn(p),
      height: ApexLayout.cardHeight,
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          kit.turnArrow(n.instruction, size: 52, color: ApexTheme.brandIn(p), hole: p.inkLift),
          const SizedBox(width: 14),
          SizedBox(
            width: 140,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(n.distance.isEmpty ? '—' : n.distance, key: const ValueKey('apex-nav-distance'), style: ApexType.style(48, ApexTheme.brandIn(p))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(n.instruction, maxLines: 2, overflow: TextOverflow.ellipsis, style: ApexType.style(28, p.bone))),
          // The route left, distance and time, as Classic's bar says it.
          if (n.totals.isNotEmpty) ...[
            const SizedBox(width: 10),
            Text(n.totals, key: const ValueKey('apex-nav-totals'), maxLines: 1, style: ApexType.style(28, p.ash, spacing: 1)),
          ],
          kit.navClose(size: const Size(80, ApexLayout.cardHeight)),
        ],
      ),
    );
  }
}

/// Now playing: track and artist over a progress line, and core's
/// previous / play-pause / next. As wide as the row leaves it.
class _MediaTab extends StatelessWidget {
  const _MediaTab(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return ApexCell(
      key: const ValueKey('apex-media'),
      palette: p,
      height: ApexLayout.rowHeight,
      padding: const EdgeInsets.only(left: 18, right: 8),
      child: Row(
        children: [
          Expanded(
            // A tap on the track opens core's volume, as the art tile did.
            child: kit.volumeKey(kit.media((context, m) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ApexType.style(28, m.hasTrack ? p.bone : p.ash)),
                    const SizedBox(height: 4),
                    Text(m.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: ApexType.style(22, p.ash, bold: false)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        height: 4,
                        child: Stack(children: [
                          Positioned.fill(child: ColoredBox(color: p.slate)),
                          FractionallySizedBox(widthFactor: m.progress, child: ColoredBox(color: ApexTheme.brandIn(p))),
                        ]),
                      ),
                    ),
                  ],
                ))),
          ),
          const SizedBox(width: 12),
          kit.mediaTransport(
            keySize: 80,
            style: ControlStyle(fill: p.slate, foreground: p.bone, radius: 4),
            primary: ControlStyle(fill: ApexTheme.brandIn(p), foreground: p.ink, radius: 4),
          ),
        ],
      ),
    );
  }
}

/// Media, then the rider's shortcut, APPS, SETTINGS and the trunk: core's
/// keys in Apex's cut, the same on the ride and on the charger. With no
/// shortcut chosen the media tab takes its room; the other keys keep their
/// size and place from the right.
class ApexBottomRow extends StatelessWidget {
  const ApexBottomRow(this.kit, {super.key});
  final ClusterKit kit;

  static const width = ApexLayout.right + ApexLayout.rightWidth - ApexLayout.left;

  /// "GET BROWSER", the longest, with its glyph.
  static const shortcutWidth = 200.0;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    final key = ControlStyle(fill: p.inkLift, foreground: p.bone, radius: 4, fontFamily: ApexType.family, labelSize: 26, onGround: true);
    return SizedBox(
      width: width,
      child: kit.shortcutKey(
        size: const Size(shortcutWidth, ApexLayout.rowHeight),
        style: ControlStyle(fill: p.inkLift, foreground: ApexTheme.brandIn(p), radius: 4, fontFamily: ApexType.family, labelSize: 26, border: ApexTheme.brandIn(p), onGround: true),
        (context, shortcut) => Row(
          children: [
            Expanded(child: _MediaTab(kit)),
            if (shortcut != null) ...[const SizedBox(width: 10), shortcut],
            const SizedBox(width: 10),
            kit.appsKey(size: const Size(150, ApexLayout.rowHeight), style: key),
            const SizedBox(width: 10),
            kit.settingsKey(size: const Size(170, ApexLayout.rowHeight), style: key),
            const SizedBox(width: 10),
            kit.trunkKey(size: const Size(120, ApexLayout.rowHeight), style: key),
          ],
        ),
      ),
    );
  }
}
