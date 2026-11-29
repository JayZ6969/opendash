import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../state/format_settings.dart';
import '../../state/last_known.dart';
import '../../state/riding_lockout.dart';
import '../../state/settings_state.dart';
import '../../state/theme_state.dart';
import '../../theme/colors.dart';
import '../../theme/dash_theme.dart';
import '../../theme/typography.dart';
import '../../util/format.dart';
import '../media/now_playing_bar.dart';
import '../../theme/tokens.dart';

class TripStrip extends ConsumerWidget {
  const TripStrip({super.key});

  static const height = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final odo = ref.watch(vehicleProvider.select((v) => v.odometer));
    final staleOdo = ref.watch(staleOdometerProvider);
    final trip = ref.watch(vehicleProvider.select((v) => v.tripMeter));
    final media = ref.watch(vehicleProvider.select((v) => v.mediaVisible));
    final riding = ref.watch(ridingLockoutProvider);
    // Not beside the media bar: it needs the room.
    final hint = !riding && !media && ref.watch(tripHintProvider) && TripHint.neverReset(trip, odo);
    final theme = ref.watch(uiThemeProvider);
    final useMiles = ref.watch(useMilesProvider);
    final unit = distanceUnit(useMiles);

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 72),
          _Reading(
            key: const ValueKey('odometer'),
            value: '${groupThousands(toDisplayDistance(staleOdo ?? odo, useMiles))} $unit',
            caption: 'odometer',
            theme: theme,
            stale: staleOdo != null,
          ),
          const SizedBox(width: 56),
          _Reading(value: '${toDisplayDistanceD(trip, useMiles).toStringAsFixed(1)} $unit', caption: 'trip', theme: theme),
          if (!riding)
            GestureDetector(
              key: const ValueKey('trip-reset'),
              behavior: HitTestBehavior.opaque,
              onTap: ref.read(tripResetProvider.notifier).open,
              child: SizedBox(
                width: DashTouch.min,
                height: height,
                child: Icon(Icons.refresh_rounded, size: 22, color: DashColors.ash),
              ),
            ),
          const SizedBox(width: 24),
          Expanded(
            child: hint
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      key: const ValueKey('trip-hint'),
                      behavior: HitTestBehavior.opaque,
                      onTap: ref.read(tripHintProvider.notifier).tap,
                      child: SizedBox(
                        height: height,
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            'Trip has never been reset',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DashText.caption(20, color: theme.ash),
                          ),
                        ),
                      ),
                    ),
                  )
                : Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedSwitcher(
                      duration: DashMotion.normal,
                      child: media ? const NowPlayingBar(key: ValueKey('media')) : const SizedBox.shrink(),
                    ),
                  ),
          ),
          const SizedBox(width: 72),
        ],
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({super.key, required this.value, required this.caption, required this.theme, this.stale = false});
  final String value;
  final String caption;
  final DashTheme theme;

  /// The last value seen, not a live one: dimmed.
  final bool stale;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(value, style: DashText.value(30, color: stale ? theme.ash : theme.bone)),
        const SizedBox(width: 10),
        Text(caption, style: DashText.caption(20, color: theme.ash)),
      ],
    );
  }
}
