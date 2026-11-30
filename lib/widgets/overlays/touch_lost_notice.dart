import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/toast_state.dart';
import '../../state/touch_watch.dart';
import 'toast_overlay.dart';

/// Says so while the rider's touches are not getting through: a tap on it
/// could not land anyway, so it asks for none and goes once touch is back.
/// Under the status strip, clear of the toast lane.
class TouchLostNotice extends ConsumerWidget {
  const TouchLostNotice({super.key});

  static const top = 84.0;

  static String messageFor(TouchLoss loss) => switch (loss) {
        TouchLoss.screenGone => 'The touchscreen stopped working',
        TouchLoss.notReachingDashboard => "Touches aren't reaching the dashboard",
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loss = ref.watch(touchWatchProvider);
    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: top),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: loss == null
                  ? const SizedBox.shrink()
                  : ToastPill(
                      key: const ValueKey('touch-lost'),
                      toast: ToastData(id: -1, message: messageFor(loss), type: ToastType.warning, duration: Duration.zero),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
