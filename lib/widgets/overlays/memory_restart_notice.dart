import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/memory_guard.dart';
import '../../state/toast_state.dart';
import 'toast_overlay.dart';

/// "Restarting OpenDash in 12 s to free memory": seen before the restart
/// so a dashboard that goes away and comes back is not taken for a crash
/// (`MemoryGuard`). Takes no touch itself: any touch anywhere puts the
/// restart off. Where a toast would go ([messagePlaceProvider]).
class MemoryRestartNoticeOverlay extends ConsumerWidget {
  const MemoryRestartNoticeOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(memoryGuardProvider);
    final place = ref.watch(messagePlaceProvider);
    return Positioned(
      left: place.centerX - 640,
      width: 1280,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: place.top),
            child: notice == null
                ? const SizedBox.shrink()
                : ToastPill(
                    key: const ValueKey('memory-restart'),
                    toast: ToastData(id: -2, message: notice.message, type: ToastType.warning, duration: Duration.zero),
                  ),
          ),
        ),
      ),
    );
  }
}
