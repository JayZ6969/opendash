import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/analytics_logger.dart';
import '../../state/phone_update_offer.dart';
import '../../state/prompt_turn.dart';
import '../../state/theme_state.dart';
import '../../theme/modal.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

/// An update the rider sent from the phone, once it is checked and ready
/// (`phoneUpdateCardProvider`), on its turn.
class PhoneUpdateCard extends ConsumerWidget {
  const PhoneUpdateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final release = ref.watch(phoneUpdateCardProvider);
    if (release == null || ref.watch(promptTurnProvider) != DashPrompt.phoneUpdate) return const SizedBox.shrink();
    final p = ref.watch(uiThemeProvider);
    final offer = ref.read(phoneUpdateOfferProvider.notifier);

    Widget button(String id, String label, VoidCallback onTap, {bool primary = false}) => GestureDetector(
          key: ValueKey(id),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.lightImpact();
            uiTap(id, {'build': release.build});
            onTap();
          },
          child: Container(
            width: 200,
            height: DashTouch.min,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: primary ? p.bone : p.slate, borderRadius: BorderRadius.circular(DashRadius.card)),
            child: Text(label, style: DashText.value(26, color: primary ? p.ink : p.bone)),
          ),
        );

    return Positioned(
      left: 240,
      right: 240,
      top: 150,
      child: Container(
        key: const ValueKey('phone-update-card'),
        padding: const EdgeInsets.all(28),
        decoration: DashModal.card(palette: p, radius: DashRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('OpenDash ${release.version} arrived from your phone',
                key: const ValueKey('phone-update-title'), style: DashText.value(30, color: p.bone)),
            const SizedBox(height: 10),
            Text('It is checked and ready. OpenDash closes for a few seconds while Android installs it. '
                'Later keeps it in Settings, Updates.',
                style: DashText.caption(22, color: p.bone)),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              button('phone-update-later', 'Later', () => offer.later(release.build)),
              const SizedBox(width: 16),
              button('phone-update-install', 'Install now', () => offer.install(release.build), primary: true),
            ]),
          ],
        ),
      ),
    );
  }
}
