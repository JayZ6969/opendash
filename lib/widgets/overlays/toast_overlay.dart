import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../state/active_theme.dart';
import '../../state/crash_recovery.dart';
import '../../state/error_state.dart';
import '../../state/firmware_state.dart';
import '../../state/memory_guard.dart';
import '../../state/overlay_state.dart';
import '../../state/safety_screen.dart';
import '../../state/screen_state.dart';
import '../../state/theme_state.dart';
import '../../state/toast_state.dart';
import '../../state/touch_watch.dart';
import '../../themes/engine/theme_api.dart' show ChromeStyle, TelltaleAnchor;
import 'alert_overlay.dart';
import '../status_bar/status_bar.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/tokens.dart';

/// Where a message (a toast, the touch notice, the memory notice) shows.
/// On the dashboard and the charging screen it takes the clock's place in
/// the status strip, in Settings and the other menus the toolbar's title:
/// it never covers what a theme or a page draws, and a theme has nothing
/// to decide for it. On the lock screen it takes the "Enter passcode"
/// heading's place over the keypad. Where none of these is up (a
/// full-screen cover such as the error screen) it is a pill of its own.
enum MessageSpot { strip, toolbar, lock, lane }

final messageSpotProvider = Provider<MessageSpot>((ref) {
  final screen = ref.watch(screenStateProvider);
  final covered = ref.watch(crashRecoveryProvider.select((c) => c.safeMode)) ||
      (ref.watch(appErrorProvider) != null && !ref.watch(errorMinimizedProvider)) ||
      ref.watch(firmwareProvider.select((f) => f.installing)) ||
      ref.watch(safetyScreenProvider.select((s) => s.screen != null)) ||
      ref.watch(serviceModeOpenProvider);
  if (covered) return MessageSpot.lane;
  if (screen == ScreenState.locked) return MessageSpot.lock;
  if (!const {ScreenState.parked, ScreenState.ready, ScreenState.riding, ScreenState.charging}.contains(screen)) return MessageSpot.lane;
  if (ref.watch(overlayToolbarVisibleProvider)) return MessageSpot.toolbar;
  // Tell-tales in the clock's place keep it: the message goes under the strip.
  if (ref.watch(activeSkinProvider.select((t) => t.host.telltales)) == TelltaleAnchor.inStatus) return MessageSpot.lane;
  return MessageSpot.strip;
});

/// The one message shown: while touches are not getting through, that
/// (a tap could not land anyway, and toasts come from taps); then a
/// restart for memory about to happen; then the toast.
final shownMessageProvider = Provider<ToastData?>((ref) {
  ref.listen(touchHintProvider, (_, h) {
    if (h != null) ref.read(touchWatchProvider.notifier).noteHinted(h.where);
  });
  final loss = ref.watch(touchWatchProvider);
  if (loss != null) {
    final hint = ref.watch(touchHintProvider);
    return ToastData(id: ToastOverlay.touchLostId, message: hint?.message ?? ToastOverlay.touchLostMessage(loss), type: ToastType.warning, duration: Duration.zero);
  }
  // The guard runs on the head unit only (`main.dart`).
  final notice = useAidlVehicle ? ref.watch(memoryGuardProvider) : null;
  if (notice != null) return ToastData(id: ToastOverlay.memoryId, message: notice.message, type: ToastType.warning, duration: Duration.zero);
  // The idle lock's countdown outranks every toast, which waits for it; the
  // side-stand hint outranks news, not a warning or an error.
  final left = ref.watch(idleLockInProvider);
  ref.listen(idleLockInProvider, (_, l) => ref.read(toastProvider.notifier).hold(l != null), fireImmediately: true);
  if (left != null) {
    return ToastData(
      id: ToastOverlay.idleLockId,
      message: left > 0 ? 'Locking in $left s' : 'Locking',
      detail: 'Touch the screen to stay unlocked',
      type: ToastType.warning,
      duration: Duration.zero,
    );
  }
  final toast = ref.watch(toastProvider);
  if (toast != null && (toast.type == ToastType.warning || toast.type == ToastType.error)) return toast;
  if (ref.watch(standUpHintProvider)) {
    return const ToastData(
      id: ToastOverlay.standUpId,
      message: 'Not locked',
      detail: 'Put the side stand down and it locks by itself',
      type: ToastType.info,
      duration: Duration.zero,
    );
  }
  return toast;
});

/// The idle lock's countdown in seconds (`VehicleNotifier.idleLockIn`).
final idleLockInProvider = Provider<int?>((ref) => _follow(ref, ref.watch(vehicleProvider.notifier).idleLockIn));

/// "Not locked": the stand is up where a lock would have come (`standUpHint`).
final standUpHintProvider = Provider<bool>((ref) => _follow(ref, ref.watch(vehicleProvider.notifier).standUpHint));

T _follow<T>(Ref ref, ValueNotifier<T> n) {
  void changed() => ref.invalidateSelf();
  n.addListener(changed);
  ref.onDispose(() => n.removeListener(changed));
  return n.value;
}

/// The message as a pill, where no strip, toolbar or lock heading is up to
/// carry it ([MessageSpot.lane]). Never blocks touch.
class ToastOverlay extends ConsumerWidget {
  const ToastOverlay({super.key});

  /// Above the bottom edge, over the error screen and the others with no strip.
  static const top = 636.0;

  /// Below the menu toolbar or the strip (and a banner under it).
  static const underToolbar = 12.0;

  static const touchLostId = -1;
  static const memoryId = -2;
  static const idleLockId = -3;
  static const standUpId = -4;

  static String touchLostMessage(TouchLoss loss) => switch (loss) {
        TouchLoss.screenGone => 'The touchscreen stopped working',
        TouchLoss.notReachingDashboard || TouchLoss.notReachingApp => "Touches aren't reaching the dashboard",
      };

  /// The key a test finds a message by: the notices keep their own.
  static Key keyFor(ToastData m) => ValueKey(switch (m.id) {
        touchLostId => 'touch-lost',
        memoryId => 'memory-restart',
        idleLockId => 'idle-lock-warning',
        standUpId => 'stand-up-hint',
        _ => 'toast',
      });

  static IconData iconFor(ToastType type) => switch (type) {
        ToastType.info => Icons.info_outline_rounded,
        ToastType.success => Icons.check_circle_outline_rounded,
        ToastType.warning => Icons.warning_amber_rounded,
        ToastType.error => Icons.error_outline_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spot = ref.watch(messageSpotProvider);
    final toast = spot == MessageSpot.lane ? ref.watch(shownMessageProvider) : null;
    final under = ref.watch(activeSkinProvider.select((t) => t.host.telltales)) == TelltaleAnchor.inStatus &&
        const {ScreenState.parked, ScreenState.ready, ScreenState.riding, ScreenState.charging}.contains(ref.watch(screenStateProvider));
    final top = under ? StatusBar.height + ref.watch(alertBannerShiftProvider) + underToolbar : ToastOverlay.top;
    return Positioned(
      left: 0,
      width: 1280,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: top),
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
                  : KeyedSubtree(key: ValueKey(toast.id), child: ToastPill(key: keyFor(toast), toast: toast)),
            ),
          ),
        ),
      ),
    );
  }
}

/// How a message and what it stands in for (the strip's clock, a menu's
/// title, the lock heading) trade places, the same everywhere: the one
/// going lifts [lift] px and fades (DashMotion.fast, easeIn), the one
/// coming rises [lift] px into place and fades in (DashMotion.normal,
/// easeOutCubic). No bounce, no overshoot; a message replacing a message
/// crossfades the same way. With the platform's animations off it is
/// instant. [child] needs a key that changes with what it shows.
class MessageSwap extends StatelessWidget {
  const MessageSwap({super.key, required this.child, this.alignment = Alignment.center});

  final Widget child;
  final AlignmentGeometry alignment;

  static const lift = 7.0;

  static Widget _transition(Widget child, Animation<double> anim) => AnimatedBuilder(
        animation: anim,
        child: child,
        builder: (context, child) {
          // Coming in rises from below; going out lifts above.
          final going = anim.status == AnimationStatus.reverse || anim.status == AnimationStatus.dismissed;
          final dy = (1 - anim.value) * (going ? -lift : lift);
          return Opacity(opacity: anim.value, child: Transform.translate(offset: Offset(0, dy), child: child));
        },
      );

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedSize(
      duration: still ? Duration.zero : DashMotion.normal,
      curve: Curves.easeOutCubic,
      alignment: alignment,
      child: AnimatedSwitcher(
        duration: still ? Duration.zero : DashMotion.normal,
        reverseDuration: still ? Duration.zero : DashMotion.fast,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: _transition,
        layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
        child: child,
      ),
    );
  }
}

/// A message in a strip's middle (the status strip's clock, the menu
/// toolbar's title), in the room the strip gives it: at [size] on one line,
/// smaller down to [floor] when that does not fit, then on two lines at
/// [floor], and cut with an ellipsis only past that. An icon and the
/// palette's colour say a warning or an error.
class StripMessage extends ConsumerWidget {
  const StripMessage({super.key, required this.message, required this.size, required this.floor, required this.height, this.lineShare = 0.7});

  final ToastData message;
  final double size;
  final double floor;
  final double height;

  /// Clear of the strip's groups on either side.
  static const padding = 24.0;

  /// One line takes at most this share of the room; a longer message goes
  /// on two lines rather than run from group to group. The lock heading,
  /// with no groups beside it, takes all of its column.
  final double lineShare;
  static const iconGap = 8.0;

  /// Two lines keep clear of the pull handle at the strip's top edge.
  static const twoLineTop = 14.0;

  /// In the theme's chrome family (`HostChoices.chrome`), in the message's
  /// own case, as the pill.
  static TextStyle textStyle(double size, Color color, ChromeStyle chrome) => chrome.text(DashText.value(size, color: color), bold: false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(uiThemeProvider);
    final chrome = ref.watch(activeSkinProvider.select((t) => t.host.chrome));
    final mark = switch (message.type) {
      ToastType.warning => theme.warning,
      ToastType.error => theme.critical,
      _ => null,
    };
    return LayoutBuilder(builder: (context, c) {
      final icon = mark == null ? 0.0 : floor + iconGap;
      final room = c.maxWidth - 2 * padding - icon;
      // Measured as the Text below lays out: the inherited style and scale.
      final inherited = DefaultTextStyle.of(context).style;
      final scaler = MediaQuery.textScalerOf(context);
      final detail = message.detail;
      // The lead of a two-part message in the mark's colour; the detail
      // after it, or on its own line.
      TextSpan span(double at, {bool split = false}) {
        final base = inherited.merge(textStyle(at, theme.bone, chrome));
        return TextSpan(
          style: base,
          children: [
            TextSpan(text: message.message, style: detail == null || mark == null ? base : base.copyWith(color: mark)),
            if (detail != null) TextSpan(text: split ? '\n$detail' : ' · $detail', style: base),
          ],
        );
      }
      TextPainter painter(double at, {int? lines, bool split = false}) => TextPainter(
            text: span(at, split: split),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: lines,
            textWidthBasis: TextWidthBasis.longestLine,
          );
      final natural = (painter(size)..layout()).width;
      // A hair under the exact fit, so rounding never cuts the last letter.
      final line = room * lineShare;
      final fit = natural <= line ? size : size * line / natural * 0.98;
      var twoLines = fit < floor;
      var wide = twoLines ? room : (painter(fit)..layout()).width;
      if (wide > line) twoLines = true;
      final shown = twoLines ? floor : fit;
      // Two lines take the width of the longer one, not all the room.
      // The two lines kept about even: the narrowest width that still
      // holds it in two, not a full line and one word.
      if (twoLines && detail != null) {
        wide = (painter(floor, lines: 2, split: true)..layout(maxWidth: room < 0 ? 0 : room)).width;
      } else if (twoLines) {
        final whole = (painter(floor)..layout()).width;
        var w = whole / 2 * 1.05;
        while (w < room) {
          final p = painter(floor, lines: 2)..layout(maxWidth: w);
          if (!p.didExceedMaxLines) break;
          w *= 1.05;
        }
        wide = (painter(floor, lines: 2)..layout(maxWidth: w < room ? w : (room < 0 ? 0 : room))).width;
      }
      final text = Text.rich(
        span(shown, split: twoLines && detail != null),
        key: const ValueKey('toast-text'),
        maxLines: twoLines ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        softWrap: twoLines,
        textAlign: TextAlign.center,
        textWidthBasis: TextWidthBasis.longestLine,
        style: textStyle(shown, theme.bone, chrome).copyWith(height: twoLines ? 1.05 : null),
      );
      return IgnorePointer(
        child: SizedBox(
        key: ToastOverlay.keyFor(message),
        height: height,
        width: (wide + 2 * padding + icon + 1).ceilToDouble().clamp(0, c.maxWidth),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padding, twoLines && height >= StatusBar.height ? twoLineTop : 0, padding, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (mark != null) ...[
                Icon(ToastOverlay.iconFor(message.type), size: floor, color: mark),
                const SizedBox(width: iconGap),
              ],
              Flexible(child: text),
            ],
          ),
        ),
        ),
      );
    });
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
                        toast.whole,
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
