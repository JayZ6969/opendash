import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../models/vehicle_data.dart';
import '../../providers/mock_provider.dart';
import '../../screens/dashboard/dashboard_screen.dart' show StateWordmark, dialMarkFor;
import '../../state/apps_state.dart';
import '../../state/format_settings.dart';
import '../../state/riding_lockout.dart';
import '../../state/theme_state.dart';
import '../../theme/colors.dart';
import '../../theme/tokens.dart';
import '../../widgets/controls/resume_projection_chip.dart';
import '../../widgets/controls/trunk_button.dart';
import '../../widgets/gauges/power_bar.dart';
import '../../widgets/gauges/speed_dial.dart';
import '../../widgets/indicators/mode_ladder.dart';
import '../../widgets/indicators/trip_strip.dart';
import '../../widgets/overlays/alert_overlay.dart';
import '../../widgets/overlays/call_overlay.dart';
import '../../widgets/panel/widget_panel.dart';
import '../../widgets/panel/performance_page.dart' show powerFraction;
import '../../widgets/overlays/nav_bar.dart' show TurnIcon, turnKindFor;
import '../../models/app_catalog.dart';
import '../../state/range_readout.dart';
import '../../state/settings_state.dart';
import '../../state/toast_state.dart';
import '../../theme/typography.dart';
import '../../util/format.dart';
import 'package:flutter/services.dart';
import '../../widgets/status_bar/status_icons.dart' show AppsIcon;
import '../../services/analytics_logger.dart';
import 'theme_api.dart';

/// Core's side of [ClusterKit]. Not exported to themes.
class CoreKit implements ClusterKit {
  CoreKit(this.palette);

  @override
  final DashPalette palette;

  /// The core controls this cluster placed, for the reachability checks.
  final placed = <String>{};

  @override
  ClassicParts get classic {
    placed.add('classic');
    return const _ClassicParts();
  }

  static Size _floor(Size s) => Size(math.max(s.width, DashTouch.min), math.max(s.height, DashTouch.min));

  @override
  Widget appsKey({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) {
    placed.add('appsKey');
    return _AppsKey(size: _floor(size), style: style ?? const ControlStyle());
  }

  Widget _read<T>(String slot, ProviderListenable<T> source, Widget Function(BuildContext, T) b) {
    placed.add(slot);
    return Consumer(builder: (context, ref, _) => b(context, ref.watch(source)));
  }

  @override
  Widget hero(Widget Function(BuildContext, HeroView) builder) => _read('hero', heroViewProvider, builder);
  @override
  Widget power(Widget Function(BuildContext, PowerView) builder) => _read('power', powerViewProvider, builder);
  @override
  Widget mode(Widget Function(BuildContext, ModeView) builder) => _read('mode', modeViewProvider, builder);
  @override
  Widget battery(Widget Function(BuildContext, BatteryView) builder) => _read('battery', batteryViewProvider, builder);
  @override
  Widget range(Widget Function(BuildContext, RangeView) builder) => _read('range', rangeViewProvider, builder);
  @override
  Widget clock(Widget Function(BuildContext, String) builder) => _read('clock', vehicleProvider.select((v) => v.time), builder);
  @override
  Widget ride(Widget Function(BuildContext, RideView) builder) => _read('ride', rideViewProvider, builder);
  @override
  Widget nav(Widget Function(BuildContext, NavView) builder) => _read('nav', navViewProvider, builder);
  @override
  Widget media(Widget Function(BuildContext, MediaView) builder) => _read('media', mediaViewProvider, builder);

  @override
  Widget alertShift(Widget Function(BuildContext, double) builder) =>
      Consumer(builder: (context, ref, _) => builder(context, ref.watch(alertBannerShiftProvider) + ref.watch(callBarShiftProvider)));

  @override
  Widget look(Widget Function(BuildContext, DashPalette, Color) builder) =>
      Consumer(builder: (context, ref, _) => builder(context, ref.watch(uiThemeProvider), ref.watch(accentProvider)));

  @override
  Widget modeBadge(Widget Function(BuildContext, ModeView, bool) draw) {
    placed.add('mode');
    return _ModeBadge(draw: draw);
  }

  @override
  Widget modePicker({required Size size, RowShape shape = RowShape.rounded, ControlStyle? style}) =>
      _ModePicker(size: size, shape: shape, style: style ?? const ControlStyle());

  @override
  Widget tripReset(Widget child) => _TripReset(child: child);

  @override
  Widget mapsKey({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) =>
      _LabelKey(id: 'maps-key', label: 'MAPS', icon: Icons.map_rounded, size: _floor(size), style: style ?? const ControlStyle(), kind: _KeyKind.maps);
  @override
  Widget settingsKey({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) => _LabelKey(
      id: 'settings-key', label: 'SETTINGS', icon: Icons.tune_rounded, size: _floor(size), style: style ?? const ControlStyle(), kind: _KeyKind.settings);
  @override
  Widget trunkKey({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) {
    placed.add('trunk');
    return _LabelKey(id: 'dash-trunk', label: 'TRUNK', icon: null, size: _floor(size), style: style ?? const ControlStyle(), kind: _KeyKind.trunk);
  }

  @override
  Widget mediaTransport({double keySize = DashTouch.min, ControlStyle? style, ControlStyle? primary}) {
    placed.add('media');
    return _Transport(size: math.max(keySize, DashTouch.min), style: style ?? const ControlStyle(), primary: primary ?? style ?? const ControlStyle());
  }

  @override
  Widget navClose({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) => _NavClose(size: _floor(size), style: style ?? const ControlStyle());

  @override
  Widget turnArrow(String instruction, {double size = 32, Color? color, Color? hole}) =>
      TurnIcon(kind: turnKindFor(instruction), size: size, color: color, hole: hole);
}

// ---------------------------------------------------------------- readouts

final heroViewProvider = Provider<HeroView>((ref) {
  final useMiles = ref.watch(useMilesProvider);
  final v = ref.watch(vehicleProvider.select((v) => (
        speed: v.speed,
        reverse: v.reverse,
        state: v.vehicleState,
        hold: v.hillHoldActive,
        stale: v.hhmisStale,
        assist: v.parkAssist,
        cruise: v.cruiseMode == CruiseMode.active ? v.cruiseSetSpeed : null,
      )));
  final unit = speedUnit(useMiles).toUpperCase();
  // Reverse is a safety state and wins over everything.
  if (v.reverse) return HeroView(kind: HeroKind.reverse, text: 'R', unit: unit, stale: false, word: StateWord.reverse, wordText: 'REVERSE');
  if (v.speed == 0 && v.state == VehicleState.parked) {
    return HeroView(kind: HeroKind.park, text: 'P', unit: unit, stale: false, word: StateWord.parked, wordText: 'PARKED');
  }
  if (v.speed == 0 && v.hold) return HeroView(kind: HeroKind.hold, text: 'H', unit: unit, stale: false, word: StateWord.hillHold, wordText: 'HILL HOLD');
  final (StateWord? word, String? text) = switch (v) {
    _ when v.stale => (StateWord.noData, 'NO DATA'),
    _ when v.assist => (StateWord.parkAssist, 'PARK ASSIST'),
    (cruise: final int set, speed: _, reverse: _, state: _, hold: _, stale: _, assist: _) =>
      (StateWord.cruise, 'CRUISE ${toDisplayDistance(set, useMiles)}'),
    _ when v.speed == 0 && v.state == VehicleState.ready => (StateWord.ready, 'READY'),
    _ => (null, null),
  };
  // A number that stopped arriving must not look live.
  return HeroView(
    kind: HeroKind.speed,
    text: v.stale ? '—' : '${toDisplayDistance(v.speed, useMiles)}',
    unit: unit,
    stale: v.stale,
    word: word,
    wordText: text,
  );
});

final powerViewProvider = Provider<PowerView>((ref) {
  final (power, maxPower, maxRegen, regenActive) =
      ref.watch(vehicleProvider.select((v) => (v.power, powerBarMaxFor(v), regenBarMaxFor(v), v.regenActive)));
  final f = powerFraction(power, maxPower: maxPower, maxRegen: maxRegen);
  return PowerView(kw: power, fraction: f, regen: f < 0 || regenActive);
});

final modeViewProvider = Provider<ModeView>((ref) {
  final riding = ref.watch(ridingLockoutProvider);
  final v = ref.watch(vehicleProvider.select((v) => (
        mode: v.driveMode,
        charging: v.isCharging,
        reverse: v.reverse,
        motorOn: v.vehicleState.motorOn,
        custom: v.customRideActive,
        label: v.customRide.label,
      )));
  final changeable = v.motorOn && !v.reverse && !v.charging && !riding;
  if (v.charging) return const ModeView(kind: ModeKind.charging, label: 'CHARGING', changeable: false);
  if (v.reverse) return const ModeView(kind: ModeKind.reverse, label: 'REVERSE', changeable: false);
  if (!v.motorOn) return const ModeView(kind: ModeKind.parked, label: 'PARK', changeable: false);
  if (v.custom) return ModeView(kind: ModeKind.custom, label: v.label.toUpperCase(), changeable: changeable);
  return ModeView(kind: ModeKind.drive, label: v.mode.label, mode: v.mode, changeable: changeable);
});

final batteryViewProvider = Provider<BatteryView>((ref) {
  final (soc, charging) = ref.watch(vehicleProvider.select((v) => (v.socKnown ? v.batterySoc : null, v.isCharging)));
  // Stock's BATTERY_LOW is SOC <= 20, as `DashColors.batteryFill`.
  final level = soc == null || soc > 20 ? Level.normal : (soc < 10 ? Level.critical : Level.warning);
  return BatteryView(soc: soc, level: level, charging: charging);
});

final rangeViewProvider = Provider<RangeView>((ref) {
  final r = ref.watch(rangeReadoutProvider);
  final useMiles = ref.watch(useMilesProvider);
  final km = r.shownKm;
  return RangeView(
    value: km == null ? null : toDisplayDistance(km, useMiles),
    unit: distanceUnit(useMiles).toUpperCase(),
    approx: r.approx,
    limp: r.kind == RangeKind.limp,
  );
});

Level _tempLevel(int t, {required int warn, required int danger}) => t > danger ? Level.critical : (t > warn ? Level.warning : Level.normal);

final rideViewProvider = Provider<RideView>((ref) {
  final useMiles = ref.watch(useMilesProvider);
  final useF = ref.watch(useFahrenheitProvider);
  final v = ref.watch(vehicleProvider.select((v) => (
        trip: v.tripMeter,
        odo: v.odometer,
        motor: v.motorTempKnown ? v.motorTemp : null,
        pack: v.batteryTempKnown ? v.batteryTemp : null,
        limits: v.thermalLimits,
      )));
  const adv = VehicleData.thermalAdvance;
  return RideView(
    trip: toDisplayDistanceD(v.trip, useMiles).toStringAsFixed(1),
    odo: groupThousands(toDisplayDistance(v.odo, useMiles)),
    distanceUnit: distanceUnit(useMiles).toUpperCase(),
    motor: v.motor == null ? null : '${toDisplayTemp(v.motor!, useF)}',
    motorLevel: v.motor == null ? Level.normal : _tempLevel(v.motor!, warn: v.limits.motorWarn - adv, danger: v.limits.motorError),
    pack: v.pack == null ? null : '${toDisplayTemp(v.pack!, useF)}',
    packLevel: v.pack == null ? Level.normal : _tempLevel(v.pack!, warn: v.limits.cellWarn - adv, danger: v.limits.cellError),
    tempUnit: useF ? '°F' : '°C',
  );
});

final navViewProvider = Provider<NavView>((ref) {
  final n = ref.watch(vehicleProvider.select((v) => (v.navActive, v.nextTurnDirection, v.distanceToTurn, v.navTotalTime, v.navTotalDistance)));
  return NavView(active: n.$1, instruction: n.$2, distance: n.$3, eta: n.$4, total: n.$5);
});

final mediaViewProvider = Provider<MediaView>((ref) {
  final m = ref.watch(vehicleProvider.select((v) => (
        playing: v.mediaPlaying,
        title: v.songTitle,
        artist: v.songArtist,
        bt: v.btConnected,
        position: v.mediaPosition,
        duration: v.mediaDuration,
      )));
  return MediaView(
    hasTrack: m.title.isNotEmpty,
    title: m.title.isNotEmpty ? m.title : (m.playing ? 'Playing' : 'No media'),
    subtitle: m.artist.isNotEmpty ? m.artist : (m.bt ? 'Phone media' : 'No phone connected'),
    playing: m.playing,
    progress: m.duration > 0 ? (m.position / m.duration).clamp(0.0, 1.0).toDouble() : 0,
  );
});

// ---------------------------------------------------------------- controls

/// Core's mode picker is open. Never outlives the stop it was opened at.
final modePickerOpenProvider = NotifierProvider<ModePickerOpen, bool>(ModePickerOpen.new);

class ModePickerOpen extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(modeViewProvider.select((m) => m.changeable), (_, can) {
      if (!can) state = false;
    });
    return false;
  }

  void toggle() => state = !state;
  void close() => state = false;
}

class _ModeBadge extends ConsumerWidget {
  const _ModeBadge({required this.draw});
  final Widget Function(BuildContext, ModeView, bool) draw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(modeViewProvider);
    final open = ref.watch(modePickerOpenProvider);
    final riding = ref.watch(ridingLockoutProvider);
    return GestureDetector(
      key: const ValueKey('mode-badge'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (riding) {
          uiTap('mode-badge', {'allowed': false, 'reason': 'riding'});
          return;
        }
        if (!m.changeable) {
          uiTap('mode-badge', {'allowed': false, 'reason': m.kind.name});
          if (m.kind != ModeKind.charging) {
            ref.read(toastProvider.notifier).show(m.kind == ModeKind.reverse ? 'Leave reverse to change mode' : 'Modes change once the scooter is ready');
          }
          return;
        }
        uiTap('mode-badge', {'allowed': true, 'open': !open});
        ref.read(modePickerOpenProvider.notifier).toggle();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: DashTouch.min, minHeight: DashTouch.min),
        child: draw(context, m, open),
      ),
    );
  }
}

class _ModePicker extends ConsumerWidget {
  const _ModePicker({required this.size, required this.shape, required this.style});
  final Size size;
  final RowShape shape;
  final ControlStyle style;

  static const rows = [DriveMode.hyper, DriveMode.sport, DriveMode.normal, DriveMode.eco];
  static const gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(modePickerOpenProvider)) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    final v = ref.watch(vehicleProvider.select((v) => (mode: v.driveMode, available: v.modesAvailable, custom: v.customRideActive)));
    final rowHeight = math.max(DashTouch.min, (size.height - gap * (rows.length - 1)) / rows.length);
    return SizedBox(
      key: const ValueKey('mode-picker'),
      width: size.width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, m) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: gap),
            GestureDetector(
              key: ValueKey('mode-row-${m.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final available = m == v.mode || m.availableIn(v.available);
                if (!available) {
                  uiTap('mode-picker', {'mode': m.name, 'allowed': false, 'reason': 'unavailable'});
                  ref.read(toastProvider.notifier).show('${m.label} is not available right now', type: ToastType.warning);
                  return;
                }
                uiTap('mode-picker', {'mode': m.name, 'allowed': true});
                ref.read(vehicleProvider.notifier).selectDriveMode(m);
                ref.read(modePickerOpenProvider.notifier).close();
              },
              child: Opacity(
                opacity: m == v.mode || m.availableIn(v.available) ? 1 : 0.35,
                child: SizedBox(
                  width: size.width,
                  height: rowHeight,
                  child: CustomPaint(
                    painter: _RowPainter(
                      shape: shape,
                      fill: m == v.mode && !v.custom ? p.accentFor(m) : p.inkLift,
                      outline: m == v.mode && !v.custom ? null : p.accentFor(m),
                      radius: style.radius,
                    ),
                    child: Center(
                      child: Text(
                        m.label,
                        style: TextStyle(
                          fontFamily: style.fontFamily ?? DashText.family,
                          fontSize: math.min(rowHeight * 0.5, 44),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 3,
                          color: m == v.mode && !v.custom ? p.ink : p.accentFor(m),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RowPainter extends CustomPainter {
  _RowPainter({required this.shape, required this.fill, required this.outline, required this.radius});
  final RowShape shape;
  final Color fill;
  final Color? outline;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final lean = shape == RowShape.slanted ? (size.height * 0.29).clamp(0.0, size.width * 0.45) : 0.0;
    final path = shape == RowShape.slanted
        ? (Path()
          ..moveTo(lean, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width - lean, size.height)
          ..lineTo(0, size.height)
          ..close())
        : (Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius))));
    canvas.drawPath(path, Paint()..color = fill);
    if (outline != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = outline!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_RowPainter o) => o.fill != fill || o.outline != outline || o.shape != shape || o.radius != radius;
}

/// Resets the trip only at a stop, through core's confirmation.
class _TripReset extends ConsumerWidget {
  const _TripReset({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final riding = ref.watch(ridingLockoutProvider);
    return GestureDetector(
      key: const ValueKey('trip-reset'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        uiTap('trip-reset', {'allowed': !riding});
        if (riding) return;
        ref.read(tripResetProvider.notifier).open();
      },
      child: ConstrainedBox(constraints: const BoxConstraints(minWidth: DashTouch.min, minHeight: DashTouch.control), child: child),
    );
  }
}

enum _KeyKind { maps, settings, trunk }

class _LabelKey extends ConsumerWidget {
  const _LabelKey({required this.id, required this.label, required this.icon, required this.size, required this.style, required this.kind});
  final String id;
  final String label;
  final IconData? icon;
  final Size size;
  final ControlStyle style;
  final _KeyKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final riding = ref.watch(ridingLockoutProvider);
    final (locked, trunkKnown, trunkOpen) = ref.watch(vehicleProvider.select((v) => (v.locked, v.trunkStateKnown, v.trunkOpen && v.trunkStateKnown)));
    // Maps is not phone projection: moving off returns to the dash, so it
    // opens only at a stop. The trunk never on the move, and only once the
    // latch is known (the command is refused on the move in core as well).
    final (enabled, refusal) = switch (kind) {
      _KeyKind.maps => (!riding && !locked, 'Maps opens when the scooter is stopped'),
      _KeyKind.settings => (true, null),
      _KeyKind.trunk => (!riding && trunkKnown, riding ? 'The trunk opens when the scooter is stopped' : null),
    };
    final shown = kind == _KeyKind.trunk && trunkOpen ? 'OPEN' : label;
    final fg = style.foreground ?? p.bone;
    return GestureDetector(
      key: ValueKey(id),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        uiTap(id, {'allowed': enabled});
        if (!enabled) {
          if (refusal != null) ref.read(toastProvider.notifier).show(refusal);
          return;
        }
        switch (kind) {
          case _KeyKind.maps:
            ref.read(appManagerProvider.notifier).launch(appCatalog.firstWhere((a) => a.id == 'maps'));
          case _KeyKind.settings:
            ref.read(settingsScreenOpenProvider.notifier).open();
          case _KeyKind.trunk:
            ref.read(vehicleProvider.notifier).toggleTrunk();
        }
      },
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.35,
        duration: DashMotion.fast,
        child: Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            color: kind == _KeyKind.trunk && trunkOpen ? p.warning.withValues(alpha: 0.2) : (style.fill ?? p.inkLift),
            borderRadius: BorderRadius.circular(style.radius),
            border: style.border == null ? null : Border.all(color: style.border!, width: 2),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 28, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                shown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: style.fontFamily ?? DashText.family,
                  fontSize: style.labelSize,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                  color: kind == _KeyKind.trunk && trunkOpen ? p.warning : fg,
                ),
              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Transport extends ConsumerWidget {
  const _Transport({required this.size, required this.style, required this.primary});
  final double size;
  final ControlStyle style;
  final ControlStyle primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final playing = ref.watch(vehicleProvider.select((v) => v.mediaPlaying));
    final n = ref.read(vehicleProvider.notifier);
    Widget key(String id, IconData icon, VoidCallback onTap, ControlStyle s) => GestureDetector(
          key: ValueKey('np-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            uiTap('np-$id');
            onTap();
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: s.fill ?? p.slate, borderRadius: BorderRadius.circular(s.radius)),
            child: Icon(icon, size: size * 0.45, color: s.foreground ?? p.bone),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        key('prev', Icons.skip_previous_rounded, n.mediaPrev, style),
        const SizedBox(width: 8),
        key('play', playing ? Icons.pause_rounded : Icons.play_arrow_rounded, playing ? n.mediaPause : n.mediaPlay, primary),
        const SizedBox(width: 8),
        key('next', Icons.skip_next_rounded, n.mediaNext, style),
      ],
    );
  }
}

class _NavClose extends ConsumerWidget {
  const _NavClose({required this.size, required this.style});
  final Size size;
  final ControlStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    return GestureDetector(
      key: const ValueKey('nav-close'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        uiTap('nav-close');
        ref.read(vehicleProvider.notifier).dismissNav();
      },
      child: SizedBox.fromSize(size: size, child: Icon(Icons.close_rounded, size: 28, color: style.foreground ?? p.ash)),
    );
  }
}

/// Opens Apps, as the status strip's key does, or goes back to a projection
/// app as Classic's chip does (only an app for the ride on the move).
class _AppsKey extends ConsumerWidget {
  const _AppsKey({required this.size, required this.style});
  final Size size;
  final ControlStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final fg = style.foreground ?? p.bone;
    final resume = ref.watch(projectionResumeProvider);
    final riding = ref.watch(ridingLockoutProvider);
    final back = resume != null && (resume.usableWhileRiding || !riding);
    return GestureDetector(
      key: const ValueKey('apps-key'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        uiTap('apps-key', {'resume': back});
        if (back) {
          ref.read(appManagerProvider.notifier).resumeProjection();
        } else {
          ref.read(appLauncherOpenProvider.notifier).open();
        }
      },
      child: Container(
        width: size.width,
        height: size.height,
        decoration: BoxDecoration(
          color: style.fill ?? p.inkLift,
          borderRadius: BorderRadius.circular(style.radius),
          border: style.border == null ? null : Border.all(color: style.border!, width: 2),
        ),
        alignment: Alignment.center,
        child: back
            ? Text(resume.chipName.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: style.fontFamily ?? DashText.family, fontSize: style.labelSize, fontWeight: FontWeight.w600, color: fg))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                AppsIcon(size: 28, color: fg),
                if (size.width >= 140) ...[
                  const SizedBox(width: 8),
                  Text('APPS', style: TextStyle(fontFamily: style.fontFamily ?? DashText.family, fontSize: style.labelSize, fontWeight: FontWeight.w600, letterSpacing: 2, color: fg)),
                ],
              ]),
      ),
    );
  }
}

class _ClassicParts implements ClassicParts {
  const _ClassicParts();

  // Each gauge sits in its own layer, so a speed tick repaints the dial
  // and nothing else on the head unit's GPU.
  @override
  Widget speedDial() => RepaintBoundary(
        child: Consumer(
          builder: (context, ref, _) => SpeedDial(
            speed: ref.watch(vehicleProvider.select((v) => v.speed)),
            accent: ref.watch(accentProvider),
            theme: ref.watch(uiThemeProvider),
            useMiles: ref.watch(useMilesProvider),
            stale: ref.watch(vehicleProvider.select((v) => v.hhmisStale)),
            mark: ref.watch(vehicleProvider.select(dialMarkFor)),
            cruiseSet: ref.watch(
              vehicleProvider.select((v) => v.cruiseMode == CruiseMode.active ? v.cruiseSetSpeed : null),
            ),
          ),
        ),
      );

  @override
  Widget powerBar() => RepaintBoundary(
        child: Center(
          child: Consumer(
            builder: (context, ref, _) => PowerBar(
              power: ref.watch(vehicleProvider.select((v) => v.power)),
              maxPower: ref.watch(vehicleProvider.select(powerBarMaxFor)),
              maxRegen: ref.watch(vehicleProvider.select(regenBarMaxFor)),
              accent: ref.watch(accentProvider),
              theme: ref.watch(uiThemeProvider),
            ),
          ),
        ),
      );

  @override
  Widget stateWordmark() => const RepaintBoundary(child: StateWordmark());

  // The ladder only matters once the motor is live; a parked scooter
  // shows the trunk button and nothing else in the left column.
  @override
  Widget modeLadder() => Consumer(
        builder: (context, ref, _) {
          final hasCustomMode = ref.watch(
            vehicleProvider.select((v) => v.customRide.enabled == true || v.customRideActive),
          );
          final rowHeight = ModeLadder.rowHeightFor(
            ModeLadder.rows.length + (hasCustomMode ? 1 : 0),
            ref.watch(alertBannerShiftProvider) + ref.watch(callBarShiftProvider),
          );
          // Not in reverse: the scooter is in none of these modes then,
          // and stock's single mode label reads REVERSE.
          final motorOn = ref.watch(vehicleProvider.select((v) => v.vehicleState.motorOn && !v.reverse));
          return AnimatedSwitcher(
            duration: DashMotion.normal,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(-0.15, 0), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: motorOn
                ? RepaintBoundary(key: const ValueKey('mode-ladder'), child: ModeLadder(rowHeight: rowHeight))
                : const SizedBox.shrink(key: ValueKey('mode-ladder-off')),
          );
        },
      );

  @override
  Widget trunk() => const RepaintBoundary(child: DashboardTrunkButton());

  @override
  Widget resumeProjection() => Consumer(
        builder: (context, ref, _) {
          final resume = ref.watch(projectionResumeProvider);
          // Only an app for the ride (phone projection, Maps) may open
          // on the move: the way back to anything else waits, out of
          // sight, for the next stop.
          final hidden = resume == null || (!resume.usableWhileRiding && ref.watch(ridingLockoutProvider));
          return hidden ? const SizedBox.shrink() : RepaintBoundary(child: ResumeProjectionChip(name: resume.chipName));
        },
      );

  @override
  Widget widgetPages() => const RepaintBoundary(child: WidgetPanel());

  @override
  Widget tripStrip() => const RepaintBoundary(child: TripStrip());
}

/// Core's background layer, from the theme's description.
class BackgroundLayer extends StatelessWidget {
  const BackgroundLayer(this.spec, {super.key});
  final BackgroundSpec spec;

  @override
  Widget build(BuildContext context) => switch (spec) {
        SolidBackground(:final color) => ColoredBox(color: color),
        GradientBackground(:final colors, :final stops, :final begin, :final end) => DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(colors: colors, stops: stops, begin: begin, end: end)),
          ),
        ImageBackground() => throw UnimplementedError('image backgrounds are not built'),
      };
}
