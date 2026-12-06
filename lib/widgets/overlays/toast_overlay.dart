import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../state/active_theme.dart';
import '../../state/overlay_state.dart';
import '../../state/screen_state.dart';
import '../../state/toast_state.dart';
import '../../themes/engine/theme_api.dart' show NavPlacement;
import '../status_bar/overlay_toolbar.dart';
import 'alert_overlay.dart';
import '../status_bar/status_bar.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/tokens.dart';

/// Where a message pill goes, its top and the x it is centred on: on the
/// lock screen in the left half under the charge, clear of the PIN dots
/// and the keypad; in Settings and the other menus right under the
/// toolbar, never over what it talks about; on the plain dashboard where
/// the theme says (`HostChoices.messageAt`), which a theme drawing nav in
/// its cluster keeps clear of its nav card (on the move the bar's lane lay
/// on the turn instruction); else the toast lane above the bottom edge,
/// higher while the nav bar shows.
final messagePlaceProvider = Provider<({double top, double centerX})>((ref) {
  final screen = ref.watch(screenStateProvider);
  if (screen == ScreenState.locked) return (top: ToastOverlay.lockTop, centerX: ToastOverlay.lockCenterX);
  if (ref.watch(overlayToolbarVisibleProvider)) {
    return (top: OverlayToolbar.height + ref.watch(alertBannerShiftProvider) + ToastOverlay.underToolbar, centerX: 640.0);
  }
  final host = ref.watch(activeSkinProvider.select((t) => t.host));
  final themed = host.messageAt;
  final dashboard = const {ScreenState.parked, ScreenState.ready, ScreenState.riding}.contains(screen) && ref.watch(overlayTitleProvider) == null;
  final navActive = ref.watch(vehicleProvider.select((v) => v.navActive));
  final navBar = navActive && host.nav == NavPlacement.bar;
  if (themed != null && dashboard && !navBar) {
    // Never on the alert banner: a place near the top drops under it.
    final banner = ref.watch(alertBannerShiftProvider);
    final under = StatusBar.height + banner + ToastOverlay.underToolbar;
    return (top: banner > 0 && themed.top < under ? under : themed.top, centerX: themed.centerX);
  }
  return (top: navBar ? ToastOverlay.topWithNav : ToastOverlay.top, centerX: 640.0);
});

/// Pill just above the trip strip, in a lane no dashboard element uses.
/// Moves up when the nav bar is showing. Never blocks touch.
class ToastOverlay extends ConsumerWidget {
  const ToastOverlay({super.key});

  static const top = 636.0;
  static const topWithNav = 572.0;

  /// Below the menu toolbar (and a banner under it).
  static const underToolbar = 12.0;

  /// The lock screen's left half (0-768) and the top there: under the
  /// charge, above Emergency, clear of the keypad from x 772.
  static const lockCenterX = 384.0;
  static const lockTop = 536.0;

  static IconData iconFor(ToastType type) => switch (type) {
        ToastType.info => Icons.info_outline_rounded,
        ToastType.success => Icons.check_circle_outline_rounded,
        ToastType.warning => Icons.warning_amber_rounded,
        ToastType.error => Icons.error_outline_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toast = ref.watch(toastProvider);
    final place = ref.watch(messagePlaceProvider);
    return Positioned(
      left: place.centerX - 640,
      width: 1280,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: AnimatedPadding(
            duration: DashMotion.fast,
            padding: EdgeInsets.only(top: place.top),
            child: AnimatedSwitcher(
              duration: DashMotion.fast,
              reverseDuration: DashMotion.fast,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(anim),
                  child: child,
                ),
              ),
              child: toast == null
                  ? const SizedBox.shrink()
                  : KeyedSubtree(key: ValueKey(toast.id), child: ToastPill(key: const ValueKey('toast'), toast: toast)),
            ),
          ),
        ),
      ),
    );
  }
}

class ToastPill extends ConsumerWidget {
  const ToastPill({super.key, required this.toast});
  final ToastData toast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = toast.type.color;
    final chrome = ref.watch(activeSkinProvider.select((t) => t.host.chrome));
    // A long message wraps; it is never cut (2026-12-01: "Light style:
    // Glacier Light. Auto brings..." ran out of the pill unread).
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 600, minHeight: 52),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DashRadius.button),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DashColors.inkLift.withValues(alpha: DashScrim.glass),
            border: Border.all(color: DashColors.slate, width: 1),
            borderRadius: BorderRadius.circular(DashRadius.button),
          ),
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: color),
                const SizedBox(width: 16),
                Icon(ToastOverlay.iconFor(toast.type), size: 26, color: color),
                const SizedBox(width: 12),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      child: Text(
                        toast.message,
                        key: const ValueKey('toast-text'),
                        // Read on the move: the riding floor, everywhere.
                        style: chrome.text(DashText.caption(DashType.ridingValue, color: DashColors.bone), bold: false),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
