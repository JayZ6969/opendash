import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'cockpit_charging.dart';
import 'cockpit_gauges.dart';
import 'cockpit_lock.dart';
import 'cockpit_parts.dart';

/// Twin-chevron twin-chevron instrument cluster for OpenDash.
class CockpitTheme extends DashSkin {
  const CockpitTheme();

  @override
  String get id => 'cockpit';

  @override
  String get name => 'Cockpit';

  @override
  ThemeCredits get credits => const ThemeCredits(
        author: 'yatin',
        license: 'GPL-3.0',
        note: 'Twin-chevron twin-chevron cluster for OpenDash.',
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
        telltales: TelltaleAnchor.inStatus,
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
        badge: BadgePlace(top: 138, onCharging: true),
        noticeAt: Offset(40, 140),
        messageAt: MessagePlace(top: 660),
      );

  @override
  List<ProtectedRegion> get protectedRegions => const [
        ProtectedRegion('left-chevron', Rect.fromLTWH(250, 100, 270, 560), kind: RegionKind.gauge),
        ProtectedRegion('right-chevron', Rect.fromLTWH(760, 100, 270, 560), kind: RegionKind.gauge),
        ProtectedRegion('center-hero', Rect.fromLTWH(445, 160, 390, 520)),
        ProtectedRegion('bottom-left', Rect.fromLTWH(60, 680, 340, 64)),
        ProtectedRegion('bottom-right', Rect.fromLTWH(880, 680, 340, 64)),
      ];

  @override
  Widget buildCluster(ClusterKit kit) => _CockpitCluster(kit);

  @override
  Widget? buildChargingFace(ClusterKit kit) => CockpitChargingFace(kit);

  @override
  Widget? buildLockFace(LockKit kit) => CockpitLockFace(kit);
}

class _CockpitCluster extends StatefulWidget {
  const _CockpitCluster(this.kit);
  final ClusterKit kit;

  @override
  State<_CockpitCluster> createState() => _CockpitClusterState();
}

class _CockpitClusterState extends State<_CockpitCluster> with SingleTickerProviderStateMixin {
  late final AnimationController _sweepCtrl;

  @override
  void initState() {
    super.initState();
    _sweepCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..forward();
  }

  @override
  void dispose() {
    _sweepCtrl.dispose();
    super.dispose();
  }

  double get _sweepValue {
    if (!_sweepCtrl.isAnimating) return 0.0;
    final p = _sweepCtrl.value;
    final tri = p < 0.5 ? p * 2.0 : (1.0 - p) * 2.0;
    return tri * tri * (3.0 - 2.0 * tri);
  }

  @override
  Widget build(BuildContext context) {
    final kit = widget.kit;
    final p = kit.palette;

    return Stack(
      key: const ValueKey('cockpit-cluster'),
      children: [
        // Twin-chevron gauges + startup sweep
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _sweepCtrl,
              builder: (context, _) {
                final sweep = _sweepValue;
                return kit.look((context, pal, accent) => kit.hero((context, h) => kit.power((context, pw) {
                      final speedNum = double.tryParse(h.text) ?? 0.0;
                      final speedFrac = sweep > 0 ? sweep : (speedNum / 120.0).clamp(0.0, 1.0);
                      final powerFrac = sweep > 0
                          ? sweep
                          : (pw.amps != 0 ? (pw.amps.abs() / 120.0).clamp(0.0, 1.0) : pw.fraction.abs().clamp(0.0, 1.0));
                      return CustomPaint(
                        painter: CockpitChevronPainter(
                          speedFraction: speedFrac,
                          powerFraction: powerFrac,
                          isRegen: sweep == 0 && pw.regen,
                          reverseMode: sweep == 0 && h.kind == HeroKind.reverse,
                          modeAccent: accent,
                          isLight: pal.isLight,
                          ink: pal.ink,
                          bone: pal.bone,
                          critical: pal.critical,
                        ),
                      );
                    })));
              },
            ),
          ),
        ),

        // Top-center clock (below core's 72px status strip)
        Positioned(
          left: 445,
          width: 390,
          top: 84,
          child: Center(
            child: kit.clock((context, t) => Text(
                  t,
                  key: const ValueKey('cockpit-clock'),
                  style: TextStyle(
                    fontFamily: 'Chakra Petch',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: p.bone,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )),
          ),
        ),

        // Left edge: App Drawer and Fault indicator
        Positioned(
          left: 44,
          top: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CockpitPressGlow(
                glowColor: p.brand ?? p.normal,
                builder: (context, pressed) => kit.appsKey(
                  size: const Size(80, 80),
                  style: ControlStyle(
                    fill: const Color(0x00000000),
                    foreground: pressed ? (p.brand ?? p.normal) : p.bone,
                    radius: 14,
                    iconOnly: true,
                    customGlyph: (c) => CockpitAppsGlyph(color: c, size: 38),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              kit.fault((context, active, critical) => CockpitFaultIndicator(active: active, critical: critical, p: p)),
            ],
          ),
        ),

        // Right edge: Trunk cutout key, Shortcut key (below trunk), and Side-stand indicator
        Positioned(
          right: 44,
          top: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CockpitPressGlow(
                glowColor: p.brand ?? p.normal,
                builder: (context, pressed) => kit.trunkKey(
                  size: const Size(80, 80),
                  style: ControlStyle(
                    fill: const Color(0x00000000),
                    foreground: pressed ? (p.brand ?? p.normal) : p.bone,
                    radius: 14,
                    iconOnly: true,
                    customGlyph: (c) => CockpitTrunkGlyph(color: c, size: 42),
                  ),
                ),
              ),
              CockpitPressGlow(
                glowColor: p.brand ?? p.normal,
                builder: (context, pressed) => kit.shortcutKey(
                  (context, key) => key == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: key,
                        ),
                  size: const Size(80, 80),
                  style: ControlStyle(
                    fill: const Color(0x00000000),
                    foreground: pressed ? (p.brand ?? p.normal) : p.bone,
                    radius: 14,
                    iconOnly: true,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              kit.sideStand((context, down) => CockpitSideStandIndicator(down: down, p: p)),
            ],
          ),
        ),

        // Center stack: constant ///M emblem, 152px speed (moves up when Nav/Media active),
        // constant TRIP/ODO (kept at original vertical position with 40px spacer)
        Positioned(
          left: 445,
          width: 390,
          top: 150,
          bottom: 98,
          child: Column(
            children: [
              CockpitEmblem(bone: p.bone),
              const SizedBox(height: 10),
              Expanded(
                child: kit.nav((context, nav) => kit.media((context, media) {
                      final hasOverlay = nav.active || media.hasTrack;
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _sweepCtrl,
                            builder: (context, _) {
                              final sweep = _sweepValue;
                              return kit.hero((context, h) {
                                final displayText = sweep > 0 ? '${(sweep * 120).round()}' : h.text;
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      displayText,
                                      key: const ValueKey('cockpit-speed'),
                                      style: TextStyle(
                                        fontFamily: 'Chakra Petch',
                                        fontSize: 152,
                                        fontWeight: FontWeight.w700,
                                        height: 0.88,
                                        letterSpacing: -2,
                                        color: h.stale
                                            ? p.ash
                                            : (h.kind == HeroKind.reverse ? p.warning : p.bone),
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    if (h.kind == HeroKind.reverse)
                                      Text(
                                        '${h.speedText ?? '0'} ${h.unit}',
                                        key: const ValueKey('cockpit-reverse-speed'),
                                        style: TextStyle(
                                          fontFamily: 'Chakra Petch',
                                          fontSize: 20,
                                          fontWeight: FontWeight.w500,
                                          color: p.bone,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      )
                                    else if (h.word == StateWord.parkAssist)
                                      Container(
                                        key: const ValueKey('cockpit-park-assist-badge'),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: p.normal.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: p.normal.withValues(alpha: 0.75), width: 1.4),
                                        ),
                                        child: Text(
                                          'PARK ASSIST',
                                          style: TextStyle(
                                            fontFamily: 'Chakra Petch',
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 2.0,
                                            color: p.normal,
                                          ),
                                        ),
                                      )
                                    else if (h.kind == HeroKind.park)
                                      kit.riderGreeting((context, greeting) => Text(
                                            greeting.toUpperCase(),
                                            key: const ValueKey('cockpit-greeting'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: p.ash),
                                          ))
                                    else
                                      Text(
                                        h.unit,
                                        style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 20, fontWeight: FontWeight.w500, color: p.ash),
                                      ),
                                  ],
                                );
                              });
                            },
                          ),
                          if (hasOverlay) const SizedBox(height: 14),
                          if (nav.active) _CockpitNavBar(kit: kit, nav: nav, p: p),
                          if (nav.active && media.hasTrack) const SizedBox(height: 8),
                          if (media.hasTrack) _CockpitMediaBar(kit: kit, media: media, p: p),
                        ],
                      );
                    })),
              ),
              // Constant TRIP (with reset button at a stop) / ODO above gear indicator
              kit.ride((context, r) => Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        kit.tripReset((context, atStop) => Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  'TRIP ${r.trip} ${r.distanceUnit}',
                                  style: TextStyle(
                                    fontFamily: 'Chakra Petch',
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                    color: p.bone,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                if (atStop)
                                  Positioned(
                                    right: -28,
                                    child: Text(
                                      '↺',
                                      key: const ValueKey('cockpit-trip-reset'),
                                      style: TextStyle(
                                        fontFamily: 'Chakra Petch',
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: p.brand ?? p.bone,
                                      ),
                                    ),
                                  ),
                              ],
                            )),
                        Transform.translate(
                          offset: const Offset(0, -6),
                          child: Text(
                            'ODO ${r.odo ?? '—'} ${r.distanceUnit}',
                            style: TextStyle(
                              fontFamily: 'Chakra Petch',
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                              color: r.odoSeen ? p.ash : p.bone,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )),
              const SizedBox(height: 40),
            ],
          ),
        ),

        // Gear indicator (D / H) positioned lower, right above the mode label
        Positioned(
          left: 445,
          width: 390,
          bottom: 64,
          child: Center(
            child: kit.hero((context, h) {
              if (h.kind == HeroKind.park || h.kind == HeroKind.reverse) {
                return const SizedBox.shrink(key: ValueKey('cockpit-gear-hidden'));
              }
              final gear = switch (h.kind) {
                HeroKind.hold => 'H',
                _ => 'D',
              };
              return Text(
                gear,
                key: const ValueKey('cockpit-gear'),
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  color: p.bone,
                  height: 1.0,
                ),
              );
            }),
          ),
        ),

        // Bottom-center: Mode label aligned vertically with Battery & Range
        Positioned(
          left: 445,
          width: 390,
          bottom: 24,
          height: 44,
          child: Center(
            child: kit.modeBadge((context, m, open) {
              if (m.kind == ModeKind.parked || m.kind == ModeKind.charging) {
                return const SizedBox.shrink();
              }
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 2.2),
                  child: Text(
                    m.label.toUpperCase(),
                    key: const ValueKey('cockpit-mode'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Chakra Petch',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.2,
                      color: m.colorIn(p),
                      height: 1.0,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),

        // Bottom-left: Segmented battery bar + larger battery % beside it
        Positioned(
          left: 60,
          bottom: 24,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              kit.battery((context, b) => CockpitSegmentedBar(soc: b.soc, p: p)),
              const SizedBox(width: 14),
              kit.battery((context, b) => Text(
                    b.soc == null ? '—%' : '${b.soc}%',
                    style: TextStyle(
                      fontFamily: 'Chakra Petch',
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: b.seen ? p.ash : p.bone,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )),
            ],
          ),
        ),

        // Bottom-right: Range (km) in matching 34px size
        Positioned(
          right: 60,
          bottom: 24,
          child: kit.range((context, r) => Text(
                r.value == null ? '— ${r.unit}' : '${r.value} ${r.unit}',
                style: TextStyle(
                  fontFamily: 'Chakra Petch',
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: r.seen ? p.ash : p.bone,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              )),
        ),
      ],
    );
  }
}

class _CockpitNavBar extends StatelessWidget {
  const _CockpitNavBar({required this.kit, required this.nav, required this.p});
  final ClusterKit kit;
  final NavView nav;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.inkLift.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.slate),
      ),
      child: Row(
        children: [
          kit.turnArrow(nav.instruction, size: 22, color: const Color(0xFF4CB4FF), hole: p.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${nav.distance} • ${nav.instruction}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 18, fontWeight: FontWeight.w600, color: p.bone),
            ),
          ),
          if (nav.time.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(nav.time, style: const TextStyle(fontFamily: 'Chakra Petch', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF4CB4FF))),
          ],
          const SizedBox(width: 4),
          kit.navClose(size: const Size(36, 36)),
        ],
      ),
    );
  }
}

class _CockpitMediaBar extends StatelessWidget {
  const _CockpitMediaBar({required this.kit, required this.media, required this.p});
  final ClusterKit kit;
  final MediaView media;
  final DashPalette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.inkLift.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.slate),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              media.subtitle.isEmpty ? media.title : '${media.title} — ${media.subtitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Chakra Petch', fontSize: 18, fontWeight: FontWeight.w600, color: p.bone),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            height: 36,
            child: FittedBox(
              fit: BoxFit.contain,
              child: kit.mediaTransport(
                keySize: 36,
                style: ControlStyle(fill: const Color(0x00000000), foreground: p.bone, radius: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
