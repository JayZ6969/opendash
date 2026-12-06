import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/catalog_format.dart';
import '../../services/analytics_logger.dart';
import '../../state/notices_state.dart';
import '../../state/theme_state.dart';
import '../../theme/dash_theme.dart';
import '../../theme/modal.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

/// A notice from the project (`noticeShownProvider`), on its turn: who it
/// is from and how much it matters, its title and text as plain text, and
/// its button. Core draws it; no theme reads it.
class NoticeCard extends ConsumerStatefulWidget {
  const NoticeCard({super.key});

  /// The words over the title, by kind: the project's own wording.
  static String kindLabel(String kind) => switch (kind) {
        'critical' => 'Important',
        'update' => 'Update',
        'warning' => 'Heads up',
        'support' => 'Support OpenDash',
        _ => 'News',
      };

  static Color kindColor(String kind, DashPalette p) => switch (kind) {
        'critical' => p.critical,
        'update' => p.normal,
        'warning' => p.warning,
        'support' => p.charging,
        _ => p.ash,
      };

  @override
  ConsumerState<NoticeCard> createState() => _NoticeCardState();
}

class _NoticeCardState extends ConsumerState<NoticeCard> {
  @override
  void initState() {
    super.initState();
    // Once each time a notice comes up, never per frame.
    ref.listenManual<CatalogNotice?>(noticeShownProvider, (was, now) {
      if (now != null && now.id != was?.id) logEvent('notices', 'shown', {'id': now.id});
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final n = ref.watch(noticeShownProvider);
    if (n == null) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    final notices = ref.read(noticesProvider.notifier);
    final action = n.action;

    Widget button(String id, String label, VoidCallback onTap, {bool primary = false}) => GestureDetector(
          key: ValueKey(id),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.lightImpact();
            uiTap(id, {'id': n.id});
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minWidth: 180),
            height: DashTouch.min,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: primary ? p.bone : p.slate, borderRadius: BorderRadius.circular(DashRadius.card)),
            child: Text(label, maxLines: 1, style: DashText.value(26, color: primary ? p.ink : p.bone)),
          ),
        );

    return Positioned(
      left: 180,
      right: 180,
      top: 110,
      child: Container(
        key: const ValueKey('notice-card'),
        padding: const EdgeInsets.all(28),
        decoration: DashModal.card(palette: p, radius: DashRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(key: const ValueKey('notice-kind'), mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: NoticeCard.kindColor(n.kind, p), shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text('From the OpenDash project · ${NoticeCard.kindLabel(n.kind)}', style: DashText.caption(20, color: p.bone)),
              ),
            ]),
            const SizedBox(height: 12),
            Text(n.title, key: const ValueKey('notice-title'), style: DashText.value(30, color: p.bone)),
            const SizedBox(height: 10),
            Text(n.body, key: const ValueKey('notice-body'), style: DashText.caption(22, color: p.bone)),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              button('notice-dismiss', n.once ? 'Got it' : 'Later', () => notices.dismiss(n), primary: action == null),
              if (action != null) ...[
                const SizedBox(width: 16),
                button('notice-action', action.label, () => notices.act(n), primary: true),
              ],
            ]),
          ],
        ),
      ),
    );
  }
}
