import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/toast_state.dart';
import '../../state/touch_watch.dart';
import 'toast_overlay.dart';

/// Says so while the rider's touches are not getting through: a tap on it
/// could not land anyway, so it asks for none and goes once touch is back.
/// After a while it says what the rider can do ([touchHintProvider]).
/// Where a toast would go ([messagePlaceProvider]); toasts come from taps,
/// so none competes with it.
class TouchLostNotice extends ConsumerWidget {
  const TouchLostNotice({super.key});

  static String messageFor(TouchLoss loss) => switch (loss) {
        TouchLoss.screenGone => 'The touchscreen stopped working',
        TouchLoss.notReachingDashboard || TouchLoss.notReachingApp => "Touches aren't reaching the dashboard",
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loss = ref.watch(touchWatchProvider);
    final hint = ref.watch(touchHintProvider);
    ref.listen(touchHintProvider, (_, h) {
      if (h != null) ref.read(touchWatchProvider.notifier).noteHinted(h.where);
    });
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: loss == null
                  ? const SizedBox.shrink()
                  : ToastPill(
                      key: const ValueKey('touch-lost'),
                      toast: ToastData(id: -1, message: hint?.message ?? messageFor(loss), type: ToastType.warning, duration: Duration.zero),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
