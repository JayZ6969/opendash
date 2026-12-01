import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../screens/settings/widgets.dart';
import '../../services/analytics_logger.dart';
import '../../state/crash_recovery.dart';
import '../../state/prompt_surface.dart';
import '../../state/riding_lockout.dart';
import '../../state/terms.dart';
import '../../theme/colors.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

/// The terms, parked only, until accepted here or in the companion app
/// (`termsPendingProvider`). Never over the speedometer: riding takes it
/// down, and it comes back once parked. "I accept" works only once the
/// whole text has been scrolled through; "Decline" opens the stock
/// dashboard.
class TermsPrompt extends ConsumerWidget {
  const TermsPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(termsPendingProvider);
    final visible = ref.watch(ownScreenVisibleProvider) && !ref.watch(ridingLockoutProvider);
    if (!pending || !visible) return const SizedBox.shrink();
    return const Positioned.fill(key: ValueKey('terms-prompt'), child: _Card());
  }
}

class _Card extends ConsumerStatefulWidget {
  const _Card();

  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> {
  bool _read = false;

  bool _check(ScrollMetrics m) {
    if (!_read && m.pixels >= m.maxScrollExtent - 8) setState(() => _read = true);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Opaque all over: nothing under the prompt answers a tap, and a tap
    // beside the card does not dismiss it.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: DashColors.ink.withValues(alpha: DashScrim.backdrop),
        child: Center(
          child: Container(
            width: 860,
            padding: const EdgeInsets.all(DashSpace.dialogPad),
            decoration: BoxDecoration(
              color: DashColors.inkLift,
              borderRadius: BorderRadius.circular(DashRadius.dialog),
              border: Border.all(color: DashColors.slate, width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(termsTitle, style: DashText.title(22, color: DashColors.bone)),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (n) => _check(n.metrics),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (n) => _check(n.metrics),
                      child: SingleChildScrollView(
                        key: const ValueKey('terms-text'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final p in termsText)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Text(p, style: DashText.caption(18, color: DashColors.bone)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButtonLink(
                      'Decline',
                      key: const ValueKey('terms-decline'),
                      onTap: () {
                        uiTap('terms-decline');
                        ref.read(termsPendingProvider.notifier).decline();
                        ref.read(crashRecoveryProvider.notifier).launchStockApp();
                      },
                    ),
                    const SizedBox(width: 8),
                    PrimaryButton(
                      _read ? 'I accept' : 'Scroll to read all',
                      key: const ValueKey('terms-accept'),
                      onTap: () {
                        uiTap('terms-accept', {'read': _read});
                        if (_read) ref.read(termsPendingProvider.notifier).accept();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
