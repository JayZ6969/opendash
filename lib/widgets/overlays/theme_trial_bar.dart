import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/analytics_logger.dart';
import '../../state/theme_trial.dart';
import '../../state/strip_edge.dart';
import '../../state/theme_state.dart';
import '../status_bar/status_bar.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../themes/registry.dart';

/// "Keep this theme?" while one is on trial. Core's, drawn above any theme
/// and under every alert and safety layer.
class ThemeTrialBar extends ConsumerWidget {
  const ThemeTrialBar({super.key});

  static const height = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trial = ref.watch(themeTrialProvider);
    if (trial == null) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    final trialNotifier = ref.read(themeTrialProvider.notifier);
    Widget button(String id, String label, VoidCallback onTap, {bool primary = false}) => GestureDetector(
          key: ValueKey(id),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.lightImpact();
            uiTap(id);
            onTap();
          },
          child: Container(
            width: 180,
            height: DashTouch.min,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary ? p.bone : p.slate,
              borderRadius: BorderRadius.circular(DashRadius.card),
            ),
            child: Text(label, style: DashText.value(26, color: primary ? p.ink : p.bone)),
          ),
        );
    return Positioned(
      left: 160,
      right: 160,
      // A theme on trial with its strip at the bottom shows the strip.
      bottom: ref.watch(stripAtBottomProvider) ? 24 + StatusBar.height : 24,
      height: height,
      child: Container(
        key: const ValueKey('theme-trial-bar'),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: p.inkLift,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: Border.all(color: p.slate, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Keep ${themeById(trial.to).name}?', style: DashText.value(28, color: p.bone)),
                  const SizedBox(height: 4),
                  Text('Going back in ${trial.secondsLeft} s', key: const ValueKey('theme-trial-countdown'), style: DashText.caption(22, color: p.ash)),
                ],
              ),
            ),
            button('theme-trial-back', 'Go back', () => trialNotifier.revert('go_back')),
            const SizedBox(width: 16),
            button('theme-trial-keep', 'Keep', trialNotifier.keep, primary: true),
          ],
        ),
      ),
    );
  }
}
