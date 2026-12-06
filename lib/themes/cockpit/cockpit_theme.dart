import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../engine/theme_api.dart';
import 'cockpit_preview.dart';
import 'cockpit_charging.dart';
import 'cockpit_gauges.dart';
import 'cockpit_lock.dart';
import 'cockpit_parts.dart';

/// Twin chevrons, speed on the left and power on the right, around a
/// big speed: a contributed theme by Yatin Manjunath (PR 9).
class CockpitTheme extends DashSkin {
  const CockpitTheme();

  @override
  String get id => 'cockpit';

  @override
  String get name => 'Cockpit';

  @override
  ThemeCredits get credits => const ThemeCredits(
        author: 'Yatinmanjunath8',
        license: 'GPL-3.0',
        note: 'Twin chevrons around a big speed. Speed on the left, power on the right.',
      );

  static const night = DashTheme(
    name: 'Cockpit',
    ink: Color(0xFF010204),
    inkLift: Color(0xFF0C121E),
    bone: Color(0xFFF4F6FA),
    ash: Color(0xFF8894A8),
    slate: Color(0xFF1E293B),
    eco: Color(0xFF39D353),
    normal: Color(0xFF4CB4FF),
    sport: Color(0xFFFF6600),
    hyper: Color(0xFFFF2EC4),
    charging: Color(0xFF22C55E),
    parked: Color(0xFF94A3B8),
    critical: Color(0xFFFF3B30),
    warning: Color(0xFFFFC53D),
    brand: Color(0xFF4CB4FF),
    diyColor: DashTheme.diyNight,
  );

  static const day = DashTheme(
    name: 'Cockpit Light',
    ink: Color(0xFFF2F4F8),
    inkLift: Color(0xFFFFFFFF),
    bone: Color(0xFF0B0F17),
    ash: Color(0xFF475569),
    slate: Color(0xFFCBD5E1),
    eco: Color(0xFF127534),
    normal: Color(0xFF1858BD),
    sport: Color(0xFFA54700),
    hyper: Color(0xFFA6158F),
    charging: Color(0xFF066991),
    parked: Color(0xFF475569),
    critical: Color(0xFFA80C24),
    warning: Color(0xFF7A5C00),
    brand: Color(0xFF1858BD),
    // Deeper than the day rose, which is near this slate parked grey to
    // protanopia.
    diyColor: Color(0xFF9E1F55),
  );

  @override
  List<PaletteSpec> get palettes => const [
        PaletteSpec('cockpit', night),
        PaletteSpec('cockpit-light', day),
      ];

  @override
  HostChoices get host => const HostChoices(
        quickControls: QuickControlsPull.topPull,
        appsEntry: {AppsEntry.swipeUp, AppsEntry.clusterKey},
        telltales: TelltaleAnchor.statusLeft,
        nav: NavPlacement.cluster,
        lock: LockStyle(
          keyShape: KeyShape.square,
          fontFamily: 'Chakra Petch',
          accent: PaletteRole.brand,
          buttonRadius: 12,
          filledButtons: false,
          upperCase: true,
          emergencyHeight: 64,
        ),
        settings: SettingsStyle(
          fontFamily: 'Chakra Petch',
          upperCase: true,
          accent: PaletteRole.brand,
          header: PaletteRole.brand,
          radius: 10,
          filled: true,
        ),
        shade: ShadeStyle(radius: 12, accent: PaletteRole.brand),
        // Between the emblem and the speed.
        badge: BadgePlace(top: CockpitLayout.badgeTop, onCharging: true),
        // Under the media keys, at a calm stop only.
        noticeAt: Offset(480, CockpitLayout.noticeTop),
        // Over the emblem, clear of the speed and the bottom row's readouts.
        messageAt: MessagePlace(top: CockpitLayout.messageTop),
      );

  @override
  ThemeTour get tour => const ThemeTour(mode: 'the word at the foot', shortcutKey: true);

  @override
  List<ProtectedRegion> get protectedRegions => const [
        ProtectedRegion('left-chevron', Rect.fromLTWH(240, 100, 260, 560), kind: RegionKind.gauge),
        ProtectedRegion('right-chevron', Rect.fromLTWH(780, 100, 260, 560), kind: RegionKind.gauge),
        ProtectedRegion('speed', Rect.fromLTWH(CockpitLayout.centerLeft, CockpitLayout.speedTop, CockpitLayout.centerWidth, 276)),
        ProtectedRegion('battery', Rect.fromLTWH(CockpitLayout.side, CockpitLayout.rowTop, 340, CockpitLayout.rowHeight)),
        ProtectedRegion('range', Rect.fromLTWH(1280 - CockpitLayout.side - 340, CockpitLayout.rowTop, 340, CockpitLayout.rowHeight)),
      ];

  @override
  Widget buildCluster(ClusterKit kit) => _CockpitCluster(kit);

  @override
  Widget? buildChargingFace(ClusterKit kit) => CockpitChargingFace(kit);

  @override
  Widget? buildLockFace(LockKit kit) => CockpitLockFace(kit);

  @override
  CustomPainter preview(DashPalette p) => CockpitPreview(p);
}

/// Where things sit on the 1280 x 768 canvas. The chevrons are painted
/// (`CockpitChevronPainter`); everything here keeps clear of them.
abstract final class CockpitLayout {
  /// Core's floor for anything tapped (`DashTouch.min`).
  static const touch = 80.0;
  static const side = 32.0;
  static const keyWidth = 184.0;

  /// The shortcut key alone, on the right where the scale leaves room:
  /// "GET BROWSER" with its glyph whole (211 px in Chakra Petch at 22).
  static const shortcutWidth = 216.0;
  /// Under the reach of core's alert banner (y 72 to 160).
  static const keyTop = 168.0;
  static const keyGap = 12.0;

  /// The trunk key, under Apps on the left; on the charger as well.
  static const trunkTop = keyTop + touch + keyGap;

  /// The temperature card, in the trunk key's row on the right.
  static const tempTop = trunkTop;
  static const centerLeft = 445.0;
  static const centerWidth = 390.0;
  static const emblemTop = 92.0;
  static const messageTop = 92.0;
  static const badgeTop = 132.0;
  /// Raised position when nav or media is active (clear of top alert bar).
  static const speedTop = 184.0;
  static const wordTop = 322.0;

  /// Centered position between the chevrons' apexes when nav & media are inactive.
  static const speedCenteredTop = 290.0;
  static const wordCenteredTop = 428.0;

  /// Nav, then media, between the chevrons' inner bars.
  static const slotTop = 356.0;
  static const navHeight = 96.0;
  static const navLeft = 420.0;
  static const navWidth = 440.0;
  static const noticeTop = 578.0;
  static const gearTop = 644.0;

  /// The trip and the odometer, in the gutters under the chevrons' bellies.
  static const meterTop = 532.0;
  static const meterWidth = 248.0;
  static const rowTop = 680.0;
  static const rowHeight = 80.0;
}

Color cockpitGlow(DashPalette p) => p.brand ?? p.normal;

/// Core's keys in Cockpit's cut, lit in the brand colour while pressed: on
/// the dash and on the charger alike.
ControlStyle cockpitKeyStyle(DashPalette p, bool pressed, {Widget Function(Color)? glyph}) => ControlStyle(
      fill: p.inkLift,
      border: p.slate,
      foreground: pressed ? cockpitGlow(p) : p.bone,
      radius: 14,
      fontFamily: CockpitType.family,
      labelSize: 22,
      customGlyph: glyph,
    );

class _CockpitCluster extends StatelessWidget {
  const _CockpitCluster(this.kit);
  final ClusterKit kit;

  @override
  Widget build(BuildContext context) {
    final p = kit.palette;
    final glow = cockpitGlow(p);
    ControlStyle keyStyle(bool pressed, {Widget Function(Color)? glyph}) => cockpitKeyStyle(p, pressed, glyph: glyph);

    return Stack(
      key: const ValueKey('cockpit-cluster'),
      children: [
        // The chevrons: speed on the left, power on the right. Core's
        // entrance fills both up and back at a start or an unlock; the
        // readouts never take part.
        Positioned.fill(
          child: RepaintBoundary(
            child: kit.entrance((context, t) {
              final sweep = cockpitSweep(t);
              return kit.look((context, pal, accent) => TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: accent),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedAccent, _) {
                      final activeAccent = animatedAccent ?? accent;
                      return kit.hero((context, h) => kit.power((context, pw) => CustomPaint(
                            painter: CockpitChevronPainter(
                              speedFraction: sweep ?? h.dial,
                              speedMax: h.dialMax,
                              speedUnit: h.unit,
                              powerFraction: sweep ?? pw.fraction.abs().clamp(0.0, 1.0),
                              powerWord: pw.regen ? 'REGEN' : pw.limited ? 'LIMIT' : 'POWER',
                              isRegen: sweep == null && pw.regen,
                              regenColor: pal.charging,
                              reverseMode: sweep == null && h.kind == HeroKind.reverse,
                              modeAccent: activeAccent,
                              isLight: pal.isLight,
                              ink: pal.ink,
                              bone: pal.bone,
                            ),
                          )));
                    },
                  ));
            }),
          ),
        ),
        // The blurred mode bars and separators, which do not move with the
        // speed: a layer of their own, redrawn only when the mode's colour
        // or the palette changes.
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: kit.look((context, pal, accent) => TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: accent),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedAccent, _) => CustomPaint(
                      painter: CockpitChevronPainter.decor(
                        modeAccent: animatedAccent ?? accent,
                        isLight: pal.isLight,
                        ink: pal.ink,
                        bone: pal.bone,
                      ),
                    ),
                  )),
            ),
          ),
        ),

        Positioned(
          left: 0,
          right: 0,
          top: CockpitLayout.emblemTop,
          child: Center(child: kit.look((context, pal, accent) => CockpitEmblem(color: accent))),
        ),

        // Apps and the trunk on the left, the rider's shortcut on the right:
        // labelled keys, clear of the chevrons' numerals.
        Positioned(
          left: CockpitLayout.side,
          top: CockpitLayout.keyTop,
          width: CockpitLayout.keyWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CockpitPressGlow(
                glowColor: glow,
                builder: (context, pressed) => kit.appsKey(
                  size: const Size(CockpitLayout.keyWidth, CockpitLayout.touch),
                  style: keyStyle(pressed, glyph: (c) => CockpitAppsGlyph(color: c, size: 32)),
                ),
              ),
              const SizedBox(height: CockpitLayout.keyGap),
              CockpitPressGlow(
                glowColor: glow,
                builder: (context, pressed) => kit.trunkKey(
                  size: const Size(CockpitLayout.keyWidth, CockpitLayout.touch),
                  style: keyStyle(pressed, glyph: (c) => CockpitTrunkGlyph(color: c, size: 36)),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: CockpitLayout.side,
          top: CockpitLayout.keyTop,
          width: CockpitLayout.shortcutWidth,
          child: CockpitPressGlow(
            glowColor: glow,
            builder: (context, pressed) => kit.shortcutKey(
              (context, key) => key ?? const SizedBox.shrink(),
              size: const Size(CockpitLayout.shortcutWidth, CockpitLayout.touch),
              style: keyStyle(pressed),
            ),
          ),
        ),

        // The temperature, only while a part is warm or hot: under the
        // shortcut key, as the trunk key is under Apps. A tap shows all four.
        Positioned(
          right: CockpitLayout.side,
          top: CockpitLayout.tempTop,
          width: CockpitLayout.keyWidth,
          child: kit.temps((context, t, tap) => t.heat ? tap(_CockpitTemps(t, p)) : const SizedBox.shrink()),
        ),

        // The speed (or P), centered when nav & media are inactive, raised when either is active.
        kit.nav((context, nav) => kit.media((context, media) {
              final hasSlot = nav.active || media.hasTrack;
              return AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: CockpitLayout.centerLeft,
                width: CockpitLayout.centerWidth,
                top: hasSlot ? CockpitLayout.speedTop : CockpitLayout.speedCenteredTop,
                child: kit.hero((context, h) => Center(
                      child: Text(
                        h.text,
                        key: const ValueKey('cockpit-speed'),
                        maxLines: 1,
                        style: CockpitType.style(152, h.stale ? p.ash : (h.kind == HeroKind.reverse ? p.warning : p.bone), height: 0.88, spacing: -2),
                      ),
                    )),
              );
            })),
        kit.nav((context, nav) => kit.media((context, media) {
              final hasSlot = nav.active || media.hasTrack;
              return AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: CockpitLayout.centerLeft,
                width: CockpitLayout.centerWidth,
                top: hasSlot ? CockpitLayout.wordTop : CockpitLayout.wordCenteredTop,
                child: kit.hero((context, h) => Center(child: _HeroWord(h, p))),
              );
            })),

        // Nav, then media; each takes the slot's top when the other is away.
        Positioned(
          left: CockpitLayout.navLeft,
          width: CockpitLayout.navWidth,
          top: CockpitLayout.slotTop,
          child: kit.nav((context, nav) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (nav.active) ...[_CockpitNav(kit: kit, nav: nav, p: p), const SizedBox(height: 8)],
                  kit.media((context, media) => media.hasTrack ? _CockpitMedia(kit: kit, media: media, p: p) : const SizedBox.shrink()),
                ],
              )),
        ),

        // The trip or this ride (a tap switches; the mark at a stop resets
        // the trip) and the odometer.
        Positioned(
          left: CockpitLayout.side,
          top: CockpitLayout.meterTop,
          width: CockpitLayout.meterWidth,
          child: kit.trip((context, t, tap, reset) => Row(
                children: [
                  Flexible(
                    child: tap(_Meter(
                      key: const ValueKey('cockpit-trip'),
                      caption: t.ride ? 'THIS RIDE' : 'TRIP',
                      value: t.text,
                      unit: t.distanceUnit,
                      p: p,
                      dim: t.value == null,
                    )),
                  ),
                  if (reset != null) reset(Icon(Icons.refresh_rounded, key: const ValueKey('cockpit-trip-reset'), size: 28, color: glow)),
                ],
              )),
        ),
        Positioned(
          right: CockpitLayout.side,
          top: CockpitLayout.meterTop,
          width: CockpitLayout.meterWidth,
          child: kit.ride((context, r) => _Meter(
                key: const ValueKey('cockpit-odo'),
                caption: 'ODO',
                value: r.odo ?? '—',
                unit: r.distanceUnit,
                p: p,
                dim: r.odoSeen,
                end: true,
              )),
        ),

        // D while driving, H on a hill hold: never on a stale reading.
        Positioned(
          left: CockpitLayout.centerLeft,
          width: CockpitLayout.centerWidth,
          top: CockpitLayout.gearTop,
          child: kit.hero((context, h) {
            if (h.stale || h.kind == HeroKind.park || h.kind == HeroKind.reverse) return const SizedBox.shrink();
            return Center(
              child: Text(h.kind == HeroKind.hold ? 'H' : 'D', key: const ValueKey('cockpit-gear'), style: CockpitType.style(32, p.bone, height: 1)),
            );
          }),
        ),

        // The bottom row: battery, mode, range.
        Positioned(
          left: CockpitLayout.side,
          top: CockpitLayout.rowTop,
          height: CockpitLayout.rowHeight,
          child: kit.battery((context, b) {
            final color = b.seen ? p.ash : levelColor(b.level, p, b.charging ? p.charging : p.bone);
            return Row(
              children: [
                CockpitSegmentedBar(key: const ValueKey('cockpit-battery-bar'), soc: b.soc, color: color, p: p),
                const SizedBox(width: 16),
                Text(b.soc == null ? '—%' : '${b.soc}%', key: const ValueKey('cockpit-soc'), style: CockpitType.style(36, color)),
              ],
            );
          }),
        ),
        Positioned(
          left: 540,
          width: 200,
          top: CockpitLayout.rowTop,
          height: CockpitLayout.rowHeight,
          // Charging says so above; parked and ride modes show in the bottom mode slot.
          child: kit.modeBadge((context, m, open) {
            if (m.kind == ModeKind.charging) return const SizedBox.shrink();
            final label = m.kind == ModeKind.parked ? 'PARKED' : m.label.toUpperCase();
            final modeColor = m.colorIn(p);
            return Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                style: CockpitType.style(26, modeColor, spacing: 2.2, height: 1).copyWith(
                  shadows: p.isLight
                      ? null
                      : [
                          Shadow(color: modeColor.withValues(alpha: 0.72), blurRadius: 14),
                          Shadow(color: modeColor.withValues(alpha: 0.40), blurRadius: 28),
                        ],
                ),
                child: Text(
                  label,
                  key: const ValueKey('cockpit-mode'),
                  maxLines: 1,
                ),
              ),
            );
          }),
        ),
        Positioned(
          right: CockpitLayout.side,
          top: CockpitLayout.rowTop,
          height: CockpitLayout.rowHeight,
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            child: kit.range((context, r) => Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(r.value == null ? '—' : '${r.value}',
                      key: const ValueKey('cockpit-range'), style: CockpitType.style(36, levelColor(r.level, p, r.approx || r.seen ? p.ash : p.bone))),
                  const SizedBox(width: 8),
                  Text('${r.unit} ${r.word}'.toUpperCase(),
                      key: const ValueKey('cockpit-range-caption'), style: CockpitType.style(22, levelColor(r.level, p, p.ash), spacing: 1.2)),
                ],
              )),
          ),
        ),

        // Core's mode picker over the middle while the badge has it open.
        Positioned(
          left: 440,
          top: 236,
          child: kit.modePicker(
            size: const Size(400, 420),
            shape: RowShape.slanted,
            style: ControlStyle(radius: 10, fontFamily: CockpitType.family, fill: p.inkLift, foreground: p.bone),
          ),
        ),
      ],
    );
  }
}

/// The unit under a speed (with READY, CRUISE or PARK ASSIST beside it),
/// or the word for P, R, H and no data.
class _HeroWord extends StatelessWidget {
  const _HeroWord(this.h, this.p);
  final HeroView h;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final word = h.word == StateWord.parked ? null : h.wordText;
    final color = switch (h.word) {
      StateWord.reverse => p.warning,
      StateWord.noData => p.ash,
      StateWord.cruise => p.eco,
      _ => p.bone,
    };
    final speed = h.kind == HeroKind.speed && !h.stale;
    return Text.rich(
      TextSpan(children: [
        if (speed) TextSpan(text: h.unit, style: TextStyle(color: p.ash)),
        if (speed && word != null) TextSpan(text: '  ·  ', style: TextStyle(color: p.ash)),
        if (word != null) TextSpan(text: word, style: TextStyle(color: color)),
      ]),
      key: const ValueKey('cockpit-word'),
      maxLines: 1,
      style: CockpitType.style(22, p.ash, spacing: 1.4),
    );
  }
}

/// A caption over a value, as the trip and the odometer.
/// The part core picked, or all four, each in its level's colour, on a
/// card like the keys'.
class _CockpitTemps extends StatelessWidget {
  const _CockpitTemps(this.t, this.p);
  final TempsView t;
  final DashPalette p;

  Widget _part(TempPart part, String key) {
    final v = t.of(part);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(part.label, maxLines: 1, style: CockpitType.style(20, v.colorIn(p, p.ash), spacing: 2, height: 1)),
        const SizedBox(height: 4),
        Text(t.textOf(part).toUpperCase(), key: ValueKey(key), maxLines: 1, style: CockpitType.style(30, v.colorIn(p, p.bone), height: 1)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: const ValueKey('cockpit-temps'),
        decoration: BoxDecoration(color: p.inkLift, border: Border.all(color: p.slate), borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: t.all ? 12 : 0),
          child: t.all
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, part) in TempPart.values.indexed) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _part(part, 'cockpit-temp-${part.name}'),
                    ],
                  ],
                )
              : SizedBox(height: CockpitLayout.touch, child: Align(alignment: Alignment.centerLeft, child: _part(t.part, 'cockpit-temp'))),
        ),
      );
}

class _Meter extends StatelessWidget {
  const _Meter({super.key, required this.caption, required this.value, required this.unit, required this.p, this.dim = false, this.end = false});
  final String caption;
  final String value;
  final String unit;
  final DashPalette p;
  final bool dim;
  final bool end;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(caption, style: CockpitType.style(20, p.ash, spacing: 2)),
          const SizedBox(height: 2),
          // A long distance shrinks a little rather than lose a digit.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: end ? Alignment.centerRight : Alignment.centerLeft,
            child: Text('$value ${unit.toUpperCase()}', maxLines: 1, style: CockpitType.style(30, dim ? p.ash : p.bone)),
          ),
        ],
      );
}

/// The turn: its arrow, the distance to it, the instruction, the route
/// left, and core's close.
class _CockpitNav extends StatelessWidget {
  const _CockpitNav({required this.kit, required this.nav, required this.p});
  final ClusterKit kit;
  final NavView nav;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    final accent = p.brand ?? p.normal;
    return Container(
      key: const ValueKey('cockpit-nav'),
      height: CockpitLayout.navHeight,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: p.inkLift,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.slate, width: 2),
      ),
      child: Row(
        children: [
          kit.turnArrow(nav.instruction, size: 56, color: accent, hole: p.inkLift),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(nav.distance.isEmpty ? '—' : nav.distance, key: const ValueKey('cockpit-nav-distance'), maxLines: 1, style: CockpitType.style(32, accent)),
                    if (nav.totals.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(nav.totals,
                            key: const ValueKey('cockpit-nav-totals'), maxLines: 1, overflow: TextOverflow.ellipsis, style: CockpitType.style(20, p.ash)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(nav.instruction,
                    key: const ValueKey('cockpit-nav-instruction'), maxLines: 1, overflow: TextOverflow.ellipsis, style: CockpitType.style(22, p.bone)),
              ],
            ),
          ),
          kit.navClose(size: const Size(CockpitLayout.touch, CockpitLayout.navHeight - 4), style: ControlStyle(foreground: p.ash)),
        ],
      ),
    );
  }
}

/// Now playing over core's previous / play-pause / next.
class _CockpitMedia extends StatelessWidget {
  const _CockpitMedia({required this.kit, required this.media, required this.p});
  final ClusterKit kit;
  final MediaView media;
  final DashPalette p;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 380,
            child: Text(
              media.subtitle.isEmpty ? media.title : '${media.title} · ${media.subtitle}',
              key: const ValueKey('cockpit-media-title'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CockpitType.style(22, p.bone),
            ),
          ),
          const SizedBox(height: 6),
          kit.mediaTransport(
            keySize: CockpitLayout.touch,
            style: ControlStyle(fill: p.inkLift, border: p.slate, foreground: p.bone, radius: 14),
            primary: ControlStyle(fill: p.brand ?? p.normal, foreground: p.ink, radius: 14),
          ),
        ],
      );
}

/// The chevrons' share during core's entrance: up to full and back down,
/// eased; null once it has run, when they show what the scooter says.
double? cockpitSweep(double t) {
  if (t >= 1) return null;
  final tri = t < 0.5 ? t * 2 : (1 - t) * 2;
  return tri * tri * (3 - 2 * tri);
}
