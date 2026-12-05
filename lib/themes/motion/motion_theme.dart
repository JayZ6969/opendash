// Motion: themes whose art moves with the ride (Pulse, Ember), first drawn
// as full layouts for S1 Dash, a fork of OpenDash, and brought here as
// themes. They share one layout: the mode and
// the speed in the middle, the battery to the left, the range to the right,
// the trip and figures under them, core's keys along the bottom. Each draws
// its own art behind that, and none paints its own ground.
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'motion_preview.dart';
import 'motion_art.dart';

abstract class MotionTheme extends DashSkin {
  const MotionTheme();

  MotionArt createArt();

  @override
  ThemeCredits get credits => const ThemeCredits(author: 'Nivas001', license: 'GPL-3.0', note: 'From the S1 Dash layouts.');

  /// The quick shade from the top as on Classic and Apex, the turn in the
  /// cluster, Apps by the swipe and by a key.
  @override
  HostChoices get host => const HostChoices(
    quickControls: QuickControlsPull.topPull,
    shade: ShadeStyle(),
    appsEntry: {AppsEntry.swipeUp, AppsEntry.clusterKey},
        settingsKey: true,
    nav: NavPlacement.cluster,
    // A toast or the touch notice between the speed and the figures: the
    // toast lane at the bottom lies on the keys.
    messageAt: MessagePlace(top: MotionLayout.unitTop + 42),
    // Under that lane, right over the figures.
    badge: BadgePlace(top: MotionLayout.figuresTop - 20),
    // Under the battery, clear of the figures.
    noticeAt: Offset(MotionLayout.sideLeft, MotionLayout.sideTop + MotionLayout.sideHeight + 16),
  );

  @override
  ThemeTour get tour => const ThemeTour(mode: 'the badge over the speed', shortcutKey: true);

  @override
  List<ProtectedRegion> get protectedRegions => const [
    ProtectedRegion('mode', MotionLayout.badge, kind: RegionKind.accentText),
    ProtectedRegion('hero', MotionLayout.hero),
    ProtectedRegion('battery', Rect.fromLTWH(MotionLayout.sideLeft, MotionLayout.sideTop, MotionLayout.sideWidth, MotionLayout.sideHeight)),
    ProtectedRegion('range', Rect.fromLTWH(MotionLayout.sideRight, MotionLayout.sideTop, MotionLayout.sideWidth, MotionLayout.sideHeight)),
    ProtectedRegion('figures', Rect.fromLTWH(MotionLayout.left, MotionLayout.figuresTop, MotionLayout.width, MotionLayout.figuresHeight)),
  ];

  @override
  Widget buildCluster(ClusterKit kit) => MotionCluster(kit, createArt);

  @override
  ThemeFamily get family => const ThemeFamily('motion', 'Motion', 'One layout, each with its own moving art');

  /// The art's own miniature on the shared layout.
  MotionArtPreview get artPreview;

  @override
  CustomPainter preview(DashPalette p) => MotionPreview(p, artPreview);
}

/// Positions on the 1280x768 canvas, under core's 72 px status strip and the
/// tell-tales' row.
abstract final class MotionLayout {
  static const left = 40.0;
  static const width = 1200.0;

  /// The art's centre: the dial the speed sits in.
  static const center = Offset(640, 370);

  static const badge = Rect.fromLTWH(540, 196, 200, 80);
  static const hero = Rect.fromLTWH(440, 284, 400, 168);
  static const unitTop = 452.0;

  static const sideLeft = 96.0;
  static const sideRight = 904.0;
  static const sideWidth = 280.0;
  static const sideTop = 300.0;
  static const sideHeight = 112.0;

  static const figuresTop = 568.0;
  static const figuresHeight = 80.0;
  static const rowTop = 656.0;
  static const rowHeight = 96.0;
}

abstract final class MotionType {
  static const family = 'Archivo';

  static TextStyle style(double size, Color color, {FontWeight weight = FontWeight.w500, double spacing = 0}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: 1.0,
    fontWeight: weight,
    letterSpacing: spacing,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

class MotionCluster extends StatelessWidget {
  const MotionCluster(this.kit, this.create, {super.key});
  final ClusterKit kit;
  final MotionArt Function() create;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    return Stack(
      children: [
        Positioned.fill(
          child: kit.entrance(
            (context, t) => kit.look(
              (context, p, accent) => kit.hero(
                (context, h) => kit.power(
                  (context, pw) => ArtLayer(
                    create: create,
                    input: ArtInput(
                      palette: p,
                      // NORMAL wears the theme's own colour, as the
                      // layouts did; every other state its accent.
                      accent: accent == p.normal ? (p.brand ?? accent) : accent,
                      speed: h.dial,
                      power: clampD(pw.fraction.abs(), 0, 1),
                      regen: pw.regen,
                      kind: h.kind,
                      riding: h.dial > 0,
                      entrance: t,
                      ground: kit.ground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(rect: MotionLayout.badge, child: kit.modeBadge((context, m, open) => _Badge(m, p))),
        Positioned.fromRect(
          rect: MotionLayout.hero,
          child: RepaintBoundary(child: _Hero(kit)),
        ),
        Positioned(left: MotionLayout.hero.left, width: MotionLayout.hero.width, top: MotionLayout.unitTop, child: _Unit(kit)),
        Positioned(left: MotionLayout.sideLeft, top: MotionLayout.sideTop, width: MotionLayout.sideWidth, child: _Battery(kit)),
        Positioned(left: MotionLayout.sideRight, top: MotionLayout.sideTop, width: MotionLayout.sideWidth, child: _Range(kit)),
        Positioned(
          left: MotionLayout.left,
          top: MotionLayout.figuresTop,
          width: MotionLayout.width,
          height: MotionLayout.figuresHeight,
          child: kit.nav(
            (context, n) => AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: n.active ? _NavCard(kit, n) : _Figures(kit)),
          ),
        ),
        Positioned(
          left: 440,
          top: 184,
          child: kit.modePicker(
            size: const Size(400, 368),
            style: ControlStyle(radius: 20, fontFamily: MotionType.family),
          ),
        ),
        Positioned(left: MotionLayout.left, top: MotionLayout.rowTop, height: MotionLayout.rowHeight, child: _BottomRow(kit)),
      ],
    );
  }
}

/// The mode's word in its colour, over a hairline of it.
class _Badge extends StatelessWidget {
  const _Badge(this.m, this.p);
  final ModeView m;
  final DashPalette p;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: m.colorIn(p)),
    duration: const Duration(milliseconds: 250),
    builder: (context, c, _) {
      final color = c ?? m.colorIn(p);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              m.label,
              key: const ValueKey('motion-mode'),
              style: MotionType.style(28, color, weight: FontWeight.w600, spacing: 6),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(width: 48, height: 3, child: ColoredBox(color: color)),
        ],
      );
    },
  );
}

class _Hero extends StatelessWidget {
  const _Hero(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.hero((context, h) {
    final p = kit.palette;
    final color = switch (h.kind) {
      HeroKind.reverse => p.warning,
      _ => h.stale ? p.ash : p.bone,
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        h.text,
        key: const ValueKey('motion-hero'),
        style: MotionType.style(168, color, weight: FontWeight.w300, spacing: -4),
      ),
    );
  });
}

/// The unit, or what the scooter is doing (READY, CRUISE, REVERSE).
class _Unit extends StatelessWidget {
  const _Unit(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.look(
    (context, p, accent) => kit.hero((context, h) {
      final word = h.wordText;
      final wordColor = switch (h.word) {
        StateWord.reverse || StateWord.noData => p.warning,
        StateWord.cruise => p.eco,
        StateWord.parkAssist => p.normal,
        StateWord.ready || StateWord.hillHold => accent,
        _ => p.ash,
      };
      final text = h.kind == HeroKind.speed && word == null ? h.unit : (word ?? h.unit);
      return SizedBox(
        height: 32,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text.toUpperCase(),
              key: const ValueKey('motion-unit'),
              style: MotionType.style(22, word == null ? p.ash : wordColor, spacing: 4),
            ),
          ),
        ),
      );
    }),
  );
}

/// A big figure over its caption.
class _Side extends StatelessWidget {
  const _Side({
    required this.value,
    required this.unit,
    required this.caption,
    required this.color,
    required this.p,
    required this.alignEnd,
    super.key,
  });
  final String value;
  final String unit;
  final String caption;
  final Color color;
  final DashPalette p;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MotionLayout.sideHeight,
    child: Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: MotionType.style(64, color, weight: FontWeight.w300),
                ),
                TextSpan(text: ' $unit', style: MotionType.style(26, p.ash)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(caption, style: MotionType.style(20, p.ash, spacing: 4)),
      ],
    ),
  );
}

class _Battery extends StatelessWidget {
  const _Battery(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.battery((context, b) {
    final p = kit.palette;
    return _Side(
      key: const ValueKey('motion-soc'),
      value: b.soc?.toString() ?? '--',
      unit: '%',
      caption: b.charging ? 'CHARGING' : 'BATTERY',
      color: levelColor(b.level, p, b.seen ? p.ash : p.bone),
      p: p,
      alignEnd: false,
    );
  });
}

class _Range extends StatelessWidget {
  const _Range(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.range((context, r) {
    final p = kit.palette;
    return _Side(
      key: const ValueKey('motion-range'),
      value: r.value == null ? '--' : '${r.approx ? '~' : ''}${r.value}',
      unit: r.unit,
      caption: r.limp ? 'LIMP RANGE' : r.word,
      color: r.limp ? p.warning : (r.approx || r.seen ? p.ash : p.bone),
      p: p,
      alignEnd: true,
    );
  });
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.p, {this.color, this.labelColor, this.valueKey});
  final String label;
  final String value;
  final DashPalette p;
  final Color? color;
  final Color? labelColor;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, maxLines: 1, style: MotionType.style(20, labelColor ?? p.ash, spacing: 4)),
      const SizedBox(height: 8),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, key: valueKey, maxLines: 1, style: MotionType.style(30, color ?? p.bone)),
      ),
    ],
  );
}

/// The trip or this ride (a tap switches; the mark at a stop resets the
/// trip), odometer, power and the temperature: core's one figure, or all
/// four in a wider cell when the rider taps it. The trip's cell is a little
/// wider than the rest, for the reset mark beside it.
class _Figures extends StatelessWidget {
  const _Figures(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    Widget cell(Widget child, {int flex = 4}) => Expanded(flex: flex, child: Center(child: child));
    Widget temp(TempsView t, TempPart part, String key) {
      final v = t.of(part);
      return _Figure(
        part.label,
        t.textOf(part),
        p,
        color: v.colorIn(p, p.bone),
        labelColor: v.level == Level.normal ? null : v.colorIn(p, p.ash),
        valueKey: ValueKey(key),
      );
    }

    return kit.temps(
      (context, t, tap) => Row(
        key: const ValueKey('motion-figures'),
        children: [
          cell(
            flex: 5,
            kit.trip(
              (context, trip, tripTap, reset) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: tripTap(
                      Center(
                        widthFactor: 1,
                        child: _Figure(
                          trip.ride ? 'THIS RIDE' : 'TRIP',
                          '${trip.text} ${trip.distanceUnit}',
                          p,
                          color: trip.value == null ? p.ash : null,
                          valueKey: const ValueKey('motion-trip'),
                        ),
                      ),
                    ),
                  ),
                  if (reset != null) reset(Icon(Icons.refresh_rounded, key: const ValueKey('motion-trip-reset-mark'), size: 26, color: p.ash)),
                ],
              ),
            ),
          ),
          cell(kit.ride((context, r) => _Figure('ODO', r.odo == null ? '—' : '${r.odo} ${r.distanceUnit}', p, color: r.odo == null || r.odoSeen ? p.ash : null))),
          cell(
            kit.power(
              (context, pw) => _Figure(pw.regen ? 'REGEN' : 'POWER', '${pw.kw.abs().toStringAsFixed(1)} kW', p, color: pw.regen ? p.charging : null),
            ),
          ),
          Expanded(
            flex: t.all ? 4 * TempPart.values.length : 4,
            child: tap(
              t.all
                  ? DecoratedBox(
                      key: const ValueKey('motion-temps'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.slate),
                      ),
                      child: Row(
                        children: [for (final part in TempPart.values) cell(temp(t, part, 'motion-temp-${part.name}'))],
                      ),
                    )
                  : Center(child: temp(t, t.part, 'motion-temp')),
            ),
          ),
        ],
      ),
    );
  }
}

/// The turn, in the figures' place while navigation runs.
class _NavCard extends StatelessWidget {
  const _NavCard(this.kit, this.n);
  final ClusterKit kit;
  final NavView n;

  @override
  Widget build(BuildContext context) => kit.look(
    (context, p, accent) => DecoratedBox(
      key: const ValueKey('motion-nav'),
      decoration: BoxDecoration(
        color: p.inkLift,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.slate),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: Row(
          children: [
            kit.turnArrow(n.instruction, size: 48, color: accent, hole: p.inkLift),
            const SizedBox(width: 16),
            SizedBox(
              width: 150,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(n.distance.isEmpty ? '—' : n.distance, style: MotionType.style(40, p.bone)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(n.instruction, maxLines: 2, overflow: TextOverflow.ellipsis, style: MotionType.style(24, p.bone)),
            ),
            if (n.totals.isNotEmpty) ...[
              const SizedBox(width: 12),
              Text(n.totals, key: const ValueKey('motion-nav-totals'), maxLines: 1, style: MotionType.style(22, p.ash)),
            ],
            kit.navClose(size: const Size(80, MotionLayout.figuresHeight)),
          ],
        ),
      ),
    ),
  );
}

/// Now playing, then the rider's shortcut, APPS, SETTINGS and the trunk:
/// core's keys, rounded, on the palette's card.
class _BottomRow extends StatelessWidget {
  const _BottomRow(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    final key = ControlStyle(fill: p.inkLift, foreground: p.bone, radius: 20, fontFamily: MotionType.family, labelSize: 22, border: p.slate);
    return SizedBox(
      width: MotionLayout.width,
      child: kit.shortcutKey(
        // "GET CARPLAY", "GET BROWSER" whole in Motion's face; the media card gives the room.
        size: const Size(240, MotionLayout.rowHeight),
        style: key,
        (context, shortcut) => Row(
          children: [
            Expanded(child: _Media(kit)),
            if (shortcut != null) ...[const SizedBox(width: 10), shortcut],
            const SizedBox(width: 10),
            kit.appsKey(size: const Size(140, MotionLayout.rowHeight), style: key),
            const SizedBox(width: 10),
            kit.settingsKey(size: const Size(176, MotionLayout.rowHeight), style: key),
            const SizedBox(width: 10),
            kit.trunkKey(size: const Size(112, MotionLayout.rowHeight), style: key),
          ],
        ),
      ),
    );
  }
}

class _Media extends StatelessWidget {
  const _Media(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) => kit.look(
    (context, p, accent) => DecoratedBox(
      key: const ValueKey('motion-media'),
      decoration: BoxDecoration(
        color: p.inkLift,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.slate),
      ),
      child: SizedBox(
        height: MotionLayout.rowHeight,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 8),
          child: Row(
            children: [
              Expanded(
                child: kit.volumeKey(
                  kit.media(
                    (context, m) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: MotionType.style(24, m.hasTrack ? p.bone : p.ash)),
                        const SizedBox(height: 6),
                        Text(
                          m.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MotionType.style(20, p.ash, weight: FontWeight.w400),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: SizedBox(
                            height: 4,
                            child: Stack(
                              children: [
                                Positioned.fill(child: ColoredBox(color: p.slate)),
                                FractionallySizedBox(
                                  widthFactor: m.progress,
                                  child: ColoredBox(color: accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              kit.mediaTransport(
                keySize: 80,
                style: ControlStyle(fill: p.slate, foreground: p.bone, radius: 40),
                primary: ControlStyle(fill: accent, foreground: p.ink, radius: 40),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
