import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/mock_provider.dart';
import '../../services/analytics_logger.dart';
import '../../state/alert_state.dart';
import '../../theme/colors.dart';
import '../../theme/modal.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

/// The low-battery deration the scooter waits on, in the middle of the
/// screen (`lowBatteryAckCardProvider`). As a banner its Got it sat among
/// banners that only inform, and riders missed it. Got it is the only way
/// out: the scooter is told when it closes, so nothing else may close it.
class LowBatteryAckCard extends ConsumerWidget {
  const LowBatteryAckCard({super.key});

  static const width = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(lowBatteryAckCardProvider);
    if (notice == null) return const SizedBox.shrink();
    return Positioned.fill(
      key: const ValueKey('low-battery-card'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: DashModal.scrim(),
          child: Center(
            child: Container(
              width: width,
              padding: const EdgeInsets.all(DashSpace.dialogPad),
              decoration: DashModal.card(edgeColor: DashColors.warning),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.battery_alert_rounded, size: 72, color: DashColors.warning),
                  const SizedBox(height: 16),
                  Text(notice.title, key: const ValueKey('low-battery-title'), style: DashText.title(36, color: DashColors.bone), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Text(
                    "The scooter won't start again until you confirm. Charge soon.",
                    style: DashText.caption(22, color: DashColors.bone),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  GestureDetector(
                    key: const ValueKey('low-battery-ack'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      uiTap('low-battery-card-ack', {'command': notice.command});
                      ref.read(vehicleProvider.notifier).ackLowBattery();
                    },
                    child: Container(
                      height: DashTouch.primary,
                      width: double.infinity,
                      decoration: BoxDecoration(color: DashColors.bone, borderRadius: BorderRadius.circular(DashRadius.button)),
                      alignment: Alignment.center,
                      child: Text('Got it', style: DashText.title(28, color: DashColors.ink)),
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
