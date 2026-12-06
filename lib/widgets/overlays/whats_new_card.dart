import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/release_notes.dart';
import '../../providers/mock_provider.dart';
import '../../services/analytics_logger.dart';
import '../../state/active_theme.dart';
import '../../themes/engine/theme_api.dart' show NavPlacement;
import '../indicators/trip_strip.dart';
import 'nav_bar.dart';
import '../../state/theme_state.dart';
import '../../state/whats_new.dart';
import '../../state/view_keep.dart';
import '../../theme/colors.dart';
import '../../theme/dash_theme.dart';
import '../../theme/modal.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../follow_codes.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Ink or bone, whichever reads on [fill]; black or white where neither
/// reaches the caption floor (a mid-tone accent on a light palette).
Color textOn(DashTheme p, Color fill) {
  final best = _contrast(p.ink, fill) >= _contrast(p.bone, fill) ? p.ink : p.bone;
  if (_contrast(best, fill) >= 4.5) return best;
  const black = Color(0xFF000000), white = Color(0xFFFFFFFF);
  return _contrast(black, fill) >= _contrast(white, fill) ? black : white;
}

/// A line's tag colour: new things wear the rider's mode, improvements the
/// charging blue, fixes the eco green. In ECO, new things take the normal
/// accent, so they are not the fixes' green.
Color noteKindColour(DashTheme p, NoteKind kind, Color accent) => switch (kind) {
      NoteKind.added => accent == p.eco ? p.normal : accent,
      NoteKind.improved => p.charging,
      NoteKind.fixed => p.eco,
    };

Widget _tag(DashTheme p, Key key, String word, Color fill, {double minWidth = 0}) => Container(
      key: key,
      constraints: BoxConstraints(minWidth: minWidth),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(DashRadius.chip)),
      child: Text(word, textAlign: TextAlign.center, style: DashText.title(20, color: textOn(p, fill)).copyWith(letterSpacing: 1)),
    );

/// A key: the primary one filled with [accent], a Show me outlined in it.
Widget _button(DashTheme p, Color accent, String id, String label, VoidCallback onTap,
        {bool primary = false, bool outlined = false, double height = DashTouch.min, IconData? icon}) =>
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
        decoration: BoxDecoration(
          color: primary ? accent : p.slate,
          borderRadius: BorderRadius.circular(DashRadius.card),
          border: outlined ? Border.all(color: accent, width: 2) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 24, color: p.bone), const SizedBox(width: 8)],
            Text(label, style: DashText.value(height < DashTouch.min ? 20 : 24, color: primary ? textOn(p, accent) : p.bone)),
          ],
        ),
      ),
    );

/// An update's notes: a card at a stop on the dash, the list it opens
/// (also opened from Settings → About), and the way back to the list after
/// a Show me.
class WhatsNewOverlay extends ConsumerWidget {
  const WhatsNewOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(whatsNewListProvider);
    return ViewKeep(id: 'whats-new', reset: open, child: _shown(ref, open));
  }

  Widget _shown(WidgetRef ref, ReleaseNotes? open) {
    if (open != null) return _List(open);
    if (!ref.watch(whatsNewTurnProvider)) return const SizedBox.shrink();
    if (ref.watch(whatsNewReturnProvider) case final visit?) return _Return(visit.notes);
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
    final accent = ref.watch(modeAccentProvider);
    final lines = ref.watch(whatsNewLinesProvider(notes));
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
          border: Border.all(color: accent, width: 2),
          boxShadow: DashModal.shadow(p),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 72,
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Updated to ${notes.version}', key: const ValueKey('whats-new-title'), style: DashText.value(28, color: p.bone)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in NoteKind.values)
                        if (lines.where((n) => n.kind == k).length case final n when n > 0)
                          _tag(p, ValueKey('whats-new-count-${k.name}'), '$n ${k.word}', noteKindColour(p, k, accent)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            _button(p, accent, 'whats-new-dismiss', 'Dismiss', ref.read(whatsNewPendingProvider.notifier).dismiss),
            const SizedBox(width: 16),
            _button(p, accent, 'whats-new-open', "What's new", () => ref.read(whatsNewListProvider.notifier).open(via: 'list'),
                primary: true),
          ],
        ),
      ),
    );
  }
}

/// Where "Back to What's new" sits: the theme's `HostChoices.noticeAt`
/// (Classic: the way back to a projection app's slot, under the trunk;
/// Apex: left of the hero), or the top of the dash, centred, where the
/// theme names none or core's nav bar is up over its place.
final whatsNewReturnAtProvider = Provider<Offset?>((ref) {
  final host = ref.watch(activeSkinProvider.select((t) => t.host));
  final at = host.noticeAt;
  if (at == null) return null;
  final navBar = host.nav == NavPlacement.bar && ref.watch(vehicleProvider.select((v) => v.navActive));
  return navBar && at.dy + DashTouch.control > 768 - TripStrip.height - NavBar.height ? null : at;
});

/// "Back to What's new": one key at a calm stop, where [whatsNewReturnAtProvider]
/// puts it (held apart from the cluster in `test/conformance`). It stays at
/// each calm stop until the list is closed.
class _Return extends ConsumerWidget {
  const _Return(this.notes);
  final ReleaseNotes notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final accent = ref.watch(modeAccentProvider);
    final left = ref.watch(whatsNewLeftProvider(notes));
    final at = ref.watch(whatsNewReturnAtProvider);
    final key = IntrinsicWidth(
      child: _button(p, accent, 'whats-new-return', left > 0 ? "Back to What's new · $left left" : "Back to What's new",
          ref.read(whatsNewListProvider.notifier).reopen,
          outlined: true, height: DashTouch.control),
    );
    if (at != null) return Positioned(left: at.dx, top: at.dy, child: key);
    return Positioned(left: 0, right: 0, top: 124, child: Center(child: key));
  }
}

class _List extends ConsumerWidget {
  const _List(this.notes);
  final ReleaseNotes notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final accent = ref.watch(modeAccentProvider);
    final list = ref.read(whatsNewListProvider.notifier);
    final lines = ref.watch(whatsNewLinesProvider(notes));
    final here = ref.watch(showMeHereProvider);
    final visited = ref.watch(whatsNewVisitProvider)?.of(notes) ?? const <String>{};
    final left = ref.watch(whatsNewLeftProvider(notes));
    return Positioned.fill(
      child: GestureDetector(
        // Taps outside the card are swallowed, not taken as a close.
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: DashModal.scrim(p),
          child: Center(
            child: Container(
              key: const ValueKey('whats-new-list'),
              width: 1040,
              constraints: const BoxConstraints(maxHeight: 700),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: p.inkLift,
                borderRadius: BorderRadius.circular(DashRadius.card),
                border: Border.all(color: accent, width: 2),
          boxShadow: DashModal.shadow(p),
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
                      if (visited.isNotEmpty) ...[
                        Text(left > 0 ? '$left left' : 'All seen',
                            key: const ValueKey('whats-new-left'), style: DashText.caption(22, color: p.ash)),
                        const SizedBox(width: 24),
                      ],
                      _button(p, accent, 'whats-new-close', 'Close', list.close, primary: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      key: const PageStorageKey('whats-new-notes'),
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
                                    _tag(p, ValueKey('whats-new-kind-$i'), n.kind.word, noteKindColour(p, n.kind, accent), minWidth: 128),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(n.text, key: ValueKey('whats-new-line-$i'), style: DashText.caption(22, color: p.bone)),
                                    ),
                                    if (showMeLabel(n, here) case final label?) ...[
                                      const SizedBox(width: 16),
                                      // Opened already: a tick and a word, not a colour; it still goes there again.
                                      if (visited.contains(n.id))
                                        _button(p, accent, 'whats-new-show-$i', 'Seen', () => list.act(n),
                                            height: DashTouch.control, icon: Icons.check_rounded)
                                      else
                                        _button(p, accent, 'whats-new-show-$i', label, () => list.act(n), outlined: true, height: DashTouch.control),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Quiet, under the notes: where the changes are shown in video.
                  Row(
                    key: const ValueKey('whats-new-follow'),
                    children: [
                      Expanded(
                        child: Text('See what changed in video, and what is coming next:',
                            key: const ValueKey('whats-new-follow-text'), style: DashText.caption(20, color: p.ash)),
                      ),
                      const SizedBox(width: 24),
                      FollowCodes(from: 'whats_new', size: 120, text: p.bone, muted: p.ash, handles: false),
                    ],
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
