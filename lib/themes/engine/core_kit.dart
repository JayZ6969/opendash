import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  Widget appsKey({Size size = const Size(DashTouch.min, DashTouch.min), ControlStyle? style}) {
    placed.add('appsKey');
    return _AppsKey(size: Size(math.max(size.width, DashTouch.min), math.max(size.height, DashTouch.min)), style: style ?? const ControlStyle());
  }
}

/// Opens Apps, as the status strip's key does; the launcher keeps its own
/// rules for what may open on the move.
class _AppsKey extends ConsumerWidget {
  const _AppsKey({required this.size, required this.style});
  final Size size;
  final ControlStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final fg = style.foreground ?? p.bone;
    return GestureDetector(
      key: const ValueKey('apps-key'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        uiTap('apps-key');
        ref.read(appLauncherOpenProvider.notifier).open();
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
        child: AppsIcon(size: 30, color: fg),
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
