import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/analytics_logger.dart';
import '../../state/theme_offer.dart';
import '../../state/theme_state.dart';
import '../../state/theme_states.dart';
import '../../state/theme_trial.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../themes/registry.dart';
import '../../screens/settings/sections/theme_picker.dart' show previewFor, previewPaletteFor;

Widget _button(WidgetRef ref, String id, String label, VoidCallback onTap, {bool primary = false}) {
  final p = ref.watch(uiThemeProvider);
  return GestureDetector(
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
      decoration: BoxDecoration(color: primary ? p.bone : p.slate, borderRadius: BorderRadius.circular(DashRadius.card)),
      child: Text(label, style: DashText.value(26, color: primary ? p.ink : p.bone)),
    ),
  );
}

/// One card, once, for a theme an update brought: only while unlocked,
/// proven stopped and with nothing else asking (`themeOfferShownProvider`).
class ThemeOfferCard extends ConsumerWidget {
  const ThemeOfferCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(themeOfferShownProvider);
    if (id == null) return const SizedBox.shrink();
    final theme = themeById(id);
    final p = ref.watch(uiThemeProvider);
    final offer = ref.read(themeOfferProvider.notifier);
    return Positioned(
      left: 240,
      right: 240,
      top: 150,
      child: Container(
        key: const ValueKey('theme-offer-card'),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: p.inkLift,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: Border.all(color: p.slate, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 190,
              height: 114,
              decoration: BoxDecoration(color: previewPaletteFor(theme, p).ink, borderRadius: BorderRadius.circular(DashRadius.card)),
              child: CustomPaint(painter: previewFor(theme, previewPaletteFor(theme, p))),
            ),
            const SizedBox(width: 28),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('New theme: ${theme.name}', style: DashText.value(30, color: p.bone)),
                  const SizedBox(height: 6),
                  Text('Try it for ${ThemeTrialNotifier.length} seconds. Your dash stays as it is unless you keep it.', style: DashText.caption(20, color: p.ash)),
                  if (theme.credits != null) ...[
                    const SizedBox(height: 4),
                    Text('by ${theme.credits!.author} · ${theme.credits!.license}', style: DashText.caption(18, color: p.ash)),
                    if (theme.credits!.note != null)
                      Text(theme.credits!.note!.split('. ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashText.caption(18, color: p.ash)),
                  ],
                  const SizedBox(height: 20),
                  Row(children: [
                    _button(ref, 'theme-offer-not-now', 'Not now', offer.notNow),
                    const SizedBox(width: 16),
                    _button(ref, 'theme-offer-try', 'Try it', offer.tryIt, primary: true),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where things are on the theme just kept (or replayed from Settings →
/// Display), once, while stopped; or, once after an update, the same tour
/// of the rider's own theme with what moved marked.
class ThemeGuideCard extends ConsumerWidget {
  const ThemeGuideCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guide = ref.watch(themeGuideProvider) ?? ref.watch(themeMovedShownProvider);
    if (guide == null) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    return Positioned(
      left: 200,
      right: 200,
      top: 110,
      child: Container(
        key: const ValueKey('theme-guide'),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: p.inkLift,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: Border.all(color: p.slate, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Where things are on ${themeById(guide.theme).name}',
                key: const ValueKey('theme-guide-title'), style: DashText.value(28, color: p.bone)),
            const SizedBox(height: 16),
            for (final (i, l) in guide.lines.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // A word, not a colour: what is somewhere new.
                    if (l.moved) ...[
                      Container(
                        key: ValueKey('theme-guide-moved-$i'),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: p.bone, borderRadius: BorderRadius.circular(DashRadius.chip)),
                        child: Text('MOVED', style: DashText.title(20, color: p.inkLift).copyWith(letterSpacing: 1)),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(child: Text(l.text, key: ValueKey('theme-guide-line-$i'), style: DashText.caption(22, color: p.bone))),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: _button(ref, 'theme-guide-done', 'Got it',
                  guide.moved ? ref.read(themeMovedProvider.notifier).seen : ref.read(themeGuideProvider.notifier).close, primary: true),
            ),
          ],
        ),
      ),
    );
  }
}

/// A theme the catalogue took off, told once with its message after the
/// rider was moved to Classic; only at a calm stop, never over the ride.
class ThemeWithdrawnCard extends ConsumerWidget {
  const ThemeWithdrawnCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final told = ref.watch(themeWithdrawnCardProvider);
    if (told == null) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    return Positioned(
      left: 240,
      right: 240,
      top: 150,
      child: Container(
        key: const ValueKey('theme-withdrawn-card'),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: p.inkLift,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: Border.all(color: p.slate, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${themeById(told.theme).name} was taken off', style: DashText.value(30, color: p.bone)),
            const SizedBox(height: 10),
            Text(told.message, style: DashText.caption(22, color: p.ash)),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: _button(ref, 'theme-withdrawn-ok', 'OK', ref.read(themeWithdrawalProvider.notifier).ok, primary: true),
            ),
          ],
        ),
      ),
    );
  }
}
