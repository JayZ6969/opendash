import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/release_notes.dart';
import '../../services/analytics_logger.dart';
import '../../state/active_theme.dart';
import '../../state/theme_offer.dart';
import '../../state/theme_state.dart';
import '../../state/whats_new.dart';
import '../../theme/dash_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

Widget _button(DashTheme p, String id, String label, VoidCallback onTap, {bool primary = false, double height = DashTouch.min}) =>
    GestureDetector(
      key: ValueKey(id),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        uiTap(id);
        onTap();
      },
      child: Container(
        constraints: BoxConstraints(minWidth: 160, minHeight: height),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: primary ? p.bone : p.slate, borderRadius: BorderRadius.circular(DashRadius.card)),
        child: Text(label, style: DashText.value(height < DashTouch.min ? 20 : 24, color: primary ? p.ink : p.bone)),
      ),
    );

/// An update's notes: a card at a stop on the dash, and the list it opens
/// (also opened from Settings → About).
class WhatsNewOverlay extends ConsumerWidget {
  const WhatsNewOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(whatsNewListProvider);
    if (open != null) return _List(open);
    final card = ref.watch(whatsNewCardProvider);
    if (card == null) return const SizedBox.shrink();
    return _Card(card);
  }
}

class _Card extends ConsumerStatefulWidget {
  const _Card(this.notes);
  final ReleaseNotes notes;

  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(whatsNewPendingProvider.notifier).cardShown();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(uiThemeProvider);
    final notes = ref.watch(whatsNewPendingProvider);
    if (notes == null) return const SizedBox.shrink();
    final count = linesFor(notes, ref.watch(themeOfferProvider)).length;
    return Positioned(
      left: 200,
      right: 200,
      top: 150,
      child: Container(
        key: const ValueKey('whats-new-card'),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: p.inkLift,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: Border.all(color: p.slate, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Updated to ${notes.version}', key: const ValueKey('whats-new-title'), style: DashText.value(28, color: p.bone)),
                  const SizedBox(height: 6),
                  Text('$count things are new', style: DashText.caption(20, color: p.ash)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            _button(p, 'whats-new-dismiss', 'Dismiss', ref.read(whatsNewPendingProvider.notifier).dismiss),
            const SizedBox(width: 16),
            _button(p, 'whats-new-open', "What's new", () => ref.read(whatsNewListProvider.notifier).open(via: 'list'),
                primary: true),
          ],
        ),
      ),
    );
  }
}

class _List extends ConsumerWidget {
  const _List(this.notes);
  final ReleaseNotes notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final list = ref.read(whatsNewListProvider.notifier);
    final lines = linesFor(notes, ref.watch(themeOfferProvider));
    final kept = ref.watch(storedThemeIdProvider);
    final skin = ref.watch(activeSkinProvider).id;
    return Positioned.fill(
      child: GestureDetector(
        // Taps outside the card are swallowed, not taken as a close.
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: p.ink.withValues(alpha: 0.75),
          child: Center(
            child: Container(
              key: const ValueKey('whats-new-list'),
              width: 1040,
              constraints: const BoxConstraints(maxHeight: 700),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: p.inkLift,
                borderRadius: BorderRadius.circular(DashRadius.card),
                border: Border.all(color: p.slate, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text("What's new in ${notes.version}",
                            key: const ValueKey('whats-new-heading'), style: DashText.value(30, color: p.bone)),
                      ),
                      _button(p, 'whats-new-close', 'Close', list.close, primary: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, n) in lines.indexed)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: DashTouch.control),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(n.text, key: ValueKey('whats-new-line-$i'), style: DashText.caption(22, color: p.bone)),
                                    ),
                                    if (showMeLabel(n, kept: kept, skin: skin) case final label?) ...[
                                      const SizedBox(width: 16),
                                      _button(p, 'whats-new-show-$i', label, () => list.act(n), height: DashTouch.control),
                                    ],
                                  ],
                                ),
                              ),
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
      ),
    );
  }
}
