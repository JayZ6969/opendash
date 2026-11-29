import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/mock_provider.dart';
import '../../services/analytics_logger.dart';
import '../../services/trusted_clock.dart';
import '../../state/apps_state.dart';
import '../../state/auto_brightness.dart';
import '../../state/firmware_state.dart';
import '../../state/format_settings.dart';
import '../../state/media_state.dart';
import '../../state/ota_state.dart';
import '../../state/riding_lockout.dart';
import '../../state/riding_settings.dart';
import '../../state/settings_state.dart';
import '../../state/theme_state.dart';
import '../../state/toast_state.dart';
import '../../theme/colors.dart';
import '../../theme/dash_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../themes/engine/theme_api.dart' show ShadeStyle;
import '../status_bar/status_bar.dart';
import '../status_bar/status_icons.dart';
import 'control_panel.dart';

/// Core's quick controls as a shade pulled down from the status strip, for a
/// theme that asks for one (`HostChoices.shade`). Ported from
/// hrishiuttekar's Apex theme (MIT): its shade re-built its own hazard and
/// beam keys; here every key is core's [QuickKey] and every card opens
/// core's screen through core's gate, so a rule changed for the edge panel
/// changes here too.
///
/// At a stop: the time and date, the quick keys (hazard, beam, restart),
/// cards into Wi-Fi, Bluetooth, Updates, Apps and Settings, and brightness
/// with Auto, over a scrim (never a blur: it costs a full-screen pass on
/// this GPU). On the move: a strip of the keys the ride allows (hazard,
/// beam, a brightness step) under the status strip and above the middle of
/// the screen. Nothing is built while it is shut.
class QuickShade extends ConsumerWidget {
  const QuickShade({super.key, required this.open, required this.shift, required this.keys, required this.style, required this.onClose});
  final bool open;

  /// How far an alert banner reaches below the strip: the shade drops under it.
  final double shift;
  final List<QuickKey> keys;
  final ShadeStyle style;
  final VoidCallback onClose;

  static const top = StatusBar.height;
  static const side = 40.0;
  static const gap = 16.0;
  static const keyWidth = 224.0;
  static const keyHeight = DashTouch.primary;
  static const cardHeight = 104.0;
  static const rowHeight = DashTouch.primary;
  static const fullHeight = gap + 64 + gap + keyHeight + gap + cardHeight + gap + rowHeight + 30;

  /// The strip on the move: the band's place, clear of the turn-signal
  /// corners and as low as one row of keys.
  static const stripInset = 120.0;
  static const stripPadding = 12.0;

  /// On the move under an alert banner a strip under the banner would reach
  /// the middle of the screen: the keys hang in a column at the right
  /// instead, as the edge panel's do, and the speed stays clear.
  static const columnRight = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final riding = ref.watch(ridingLockoutProvider);
    final p = ref.watch(uiThemeProvider);
    final compact = shift > 0;
    final size = compact ? DashTouch.min : keyHeight;
    final column = riding && compact;
    final height = column
        ? keys.length * size + (keys.length - 1) * stripPadding + 2 * stripPadding
        : riding
            ? size + 2 * stripPadding
            : fullHeight;
    final (double? left, double right, double? width) = column
        ? (null, columnRight, keyWidth + 2 * stripPadding)
        : riding
            ? (stripInset, stripInset, null)
            : (0.0, 0.0, null);
    void closeOnSwipeUp(DragEndDetails d) {
      if ((d.primaryVelocity ?? 0) < -ControlPanel.swipeVelocity) onClose();
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: DashMotion.normal,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        if (t == 0) return const SizedBox.shrink();
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !open,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  onVerticalDragEnd: closeOnSwipeUp,
                  child: ColoredBox(key: const ValueKey('ctl-scrim'), color: p.ink.withValues(alpha: (riding ? 0.15 : 0.5) * t)),
                ),
              ),
            ),
            // Clipped at its top: it slides out from under the strip and
            // never over the banner above it.
            Positioned(
              left: left,
              right: right,
              width: width,
              top: top + shift,
              height: height,
              child: ClipRect(
                child: FractionalTranslation(
                  translation: Offset(0, t - 1),
                  child: IgnorePointer(ignoring: !open, child: child),
                ),
              ),
            ),
          ],
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragEnd: closeOnSwipeUp,
        child: riding
            ? _Strip(keys: keys, size: size, style: style, palette: p, column: column)
            : _Full(keys: keys, style: style, onClose: onClose),
      ),
    );
  }
}

TextStyle _label(ShadeStyle s, double size, Color color, {FontWeight weight = FontWeight.w600, double spacing = 2}) =>
    TextStyle(fontFamily: s.fontFamily ?? DashText.family, fontSize: size, fontWeight: weight, letterSpacing: spacing, color: color);

BoxDecoration _surface(DashTheme p, Color accent) => BoxDecoration(
      color: p.ink,
      border: Border(bottom: BorderSide(color: accent, width: 3)),
    );

/// On the move: the keys the ride allows, nothing that waits for a stop.
class _Strip extends StatelessWidget {
  const _Strip({required this.keys, required this.size, required this.style, required this.palette, required this.column});
  final List<QuickKey> keys;
  final double size;
  final ShadeStyle style;
  final DashTheme palette;
  final bool column;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final decoration = BoxDecoration(
      color: p.ink,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(style.radius)),
    );
    if (column) {
      return Container(
        key: const ValueKey('quick-shade-strip'),
        padding: const EdgeInsets.all(QuickShade.stripPadding),
        decoration: decoration,
        child: Column(
          children: [
            for (final (i, k) in keys.indexed) ...[
              if (i > 0) const SizedBox(height: QuickShade.stripPadding),
              _ShadeKey(k, height: size, style: style, palette: p),
            ],
          ],
        ),
      );
    }
    return Container(
      key: const ValueKey('quick-shade-strip'),
      padding: const EdgeInsets.symmetric(horizontal: QuickShade.stripPadding),
      decoration: decoration,
      child: Row(
        children: [
          for (final (i, k) in keys.indexed) ...[
            if (i > 0) const SizedBox(width: QuickShade.gap),
            _ShadeKey(k, height: size, style: style, palette: p),
          ],
          const Spacer(),
          Text('MORE WHEN STOPPED', style: _label(style, 20, p.ash)),
          const SizedBox(width: QuickShade.gap),
        ],
      ),
    );
  }
}

/// At a stop.
class _Full extends ConsumerWidget {
  const _Full({required this.keys, required this.style, required this.onClose});
  final List<QuickKey> keys;
  final ShadeStyle style;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(uiThemeProvider);
    final live = ref.watch(accentProvider);
    final accent = style.accent?.of(p) ?? live;
    final v = ref.watch(vehicleProvider.select((v) => (
          time: v.time,
          soc: v.socKnown ? v.batterySoc : null,
          wifi: v.wifiConnected,
          bt: v.btConnected,
          locked: v.locked,
        )));
    final riding = ref.watch(ridingLockoutProvider);
    final update = ref.watch(bellProvider);
    final dateOrder = ref.watch(dateOrderProvider);
    final interactive = !riding && !v.locked;
    // The richer brightness row stands for the step key here, and Settings
    // is a card.
    final shown = keys.where((k) => k.id != 'ctl-brightness' && k.id != 'ctl-settings');

    Widget card(String id, {required Widget icon, required String title, required String status, bool lit = false, required VoidCallback run, VoidCallback? hold}) =>
        _Card(
          id: id,
          icon: icon,
          title: title,
          status: status,
          lit: lit,
          enabled: interactive,
          style: style,
          palette: p,
          accent: accent,
          onTap: () {
            uiTap(id, {'allowed': interactive});
            if (!interactive) {
              ref.read(toastProvider.notifier).show('Available when the scooter is stopped');
              return;
            }
            HapticFeedback.selectionClick();
            onClose();
            run();
          },
          onLongPress: hold == null || !interactive
              ? null
              : () {
                  uiLongPress(id);
                  onClose();
                  hold();
                },
        );

    return Container(
      key: const ValueKey('quick-shade'),
      padding: const EdgeInsets.fromLTRB(QuickShade.side, QuickShade.gap, QuickShade.side, 0),
      decoration: _surface(p, accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(v.time, key: const ValueKey('shade-clock'), style: _label(style, 48, p.bone, spacing: 0)),
                const SizedBox(width: 20),
                // No date while the clock cannot be right (the time reads --:--).
                if (TrustedClock.trusted)
                  Text(formatDate(TrustedClock.wall(), order: dateOrder).toUpperCase(),
                      key: const ValueKey('shade-date'), style: _label(style, 24, p.ash)),
                const Spacer(),
                Text(v.soc == null ? '—' : '${v.soc}%', key: const ValueKey('shade-battery'), style: _label(style, 32, p.bone, spacing: 0)),
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          SizedBox(
            height: QuickShade.keyHeight,
            child: Row(
              children: [
                for (final (i, k) in shown.indexed) ...[
                  if (i > 0) const SizedBox(width: QuickShade.gap),
                  _ShadeKey(k, height: QuickShade.keyHeight, style: style, palette: p),
                ],
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          SizedBox(
            height: QuickShade.cardHeight,
            child: Row(
              children: [
                // As the strip's Wi-Fi icon: Android's panel, a long press
                // for Settings → Connectivity.
                card('shade-wifi',
                    icon: WifiIcon(on: v.wifi),
                    title: 'WI-FI',
                    status: v.wifi ? 'Connected' : 'Not connected',
                    lit: v.wifi,
                    run: () => ref.read(appManagerProvider.notifier).openWifiPanel('quick_shade'),
                    hold: () {
                      ref.read(settingsScreenOpenProvider.notifier).open();
                      if (ref.read(settingsScreenOpenProvider)) {
                        ref.read(settingsSectionProvider.notifier).set(SettingsSection.connectivity);
                      }
                    }),
                const SizedBox(width: QuickShade.gap),
                card('shade-bt',
                    icon: BluetoothIcon(on: v.bt, size: 26),
                    title: 'BLUETOOTH',
                    status: v.bt ? 'Connected' : 'Not connected',
                    lit: v.bt,
                    run: ref.read(btScreenOpenProvider.notifier).open),
                const SizedBox(width: QuickShade.gap),
                card('shade-updates',
                    icon: BellIcon(badge: update),
                    title: 'UPDATES',
                    status: update ? 'Update ready' : 'Nothing new',
                    lit: update,
                    run: ref.read(otaScreenOpenProvider.notifier).open),
                const SizedBox(width: QuickShade.gap),
                card('shade-apps', icon: AppsIcon(size: 26, color: p.bone), title: 'APPS', status: 'All apps', run: ref.read(appLauncherOpenProvider.notifier).open),
                const SizedBox(width: QuickShade.gap),
                card('shade-settings',
                    icon: GearIcon(size: 26, color: p.bone), title: 'SETTINGS', status: 'Display, riding', run: ref.read(settingsScreenOpenProvider.notifier).open),
              ],
            ),
          ),
          const SizedBox(height: QuickShade.gap),
          _BrightnessRow(style: style, palette: p, accent: accent),
          const Spacer(),
          Center(
            child: Container(
              width: 72,
              height: 6,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: p.ash, borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quick key with room for its word.
class _ShadeKey extends StatelessWidget {
  const _ShadeKey(this.k, {required this.height, required this.style, required this.palette});
  final QuickKey k;
  final double height;
  final ShadeStyle style;
  final DashTheme palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final fill = k.active ? (k.activeColor ?? p.bone) : p.inkLift;
    final fg = k.foreground;
    return GestureDetector(
      key: ValueKey(k.id),
      behavior: HitTestBehavior.opaque,
      onTap: k.enabled
          ? () {
              HapticFeedback.lightImpact();
              k.onTap();
            }
          : null,
      onLongPress: k.enabled ? k.onLongPress : null,
      child: AnimatedOpacity(
        opacity: k.enabled ? 1 : 0.35,
        duration: DashMotion.fast,
        child: AnimatedContainer(
          duration: DashMotion.fast,
          width: QuickShade.keyWidth,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(style.radius),
            border: k.armed ? Border.all(color: p.critical, width: 2.5) : null,
          ),
          child: Row(
            children: [
              SizedBox(width: 44, child: Center(child: k.icon(fg))),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  k.word,
                  key: ValueKey('${k.id}-label'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: _label(style, 24, k.active ? p.ink : (k.captionColor ?? p.bone)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.id,
    required this.icon,
    required this.title,
    required this.status,
    required this.lit,
    required this.enabled,
    required this.style,
    required this.palette,
    required this.accent,
    required this.onTap,
    this.onLongPress,
  });
  final String id;
  final Widget icon;
  final String title;
  final String status;

  /// Connected, or an update waiting: marked in the accent, and the status
  /// in full white, so it never rests on colour alone.
  final bool lit;
  final bool enabled;
  final ShadeStyle style;
  final DashTheme palette;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Expanded(
      child: GestureDetector(
        key: ValueKey(id),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.35,
          duration: DashMotion.fast,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: p.inkLift, borderRadius: BorderRadius.circular(style.radius)),
            child: Stack(
              children: [
                if (lit) Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: accent)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
                  child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    SizedBox(width: 30, height: 30, child: Center(child: icon)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: _label(style, 24, p.bone))),
                  ],
                ),
                Text(status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _label(style, 20, lit ? p.bone : p.ash, weight: FontWeight.w400, spacing: 0.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brightness as Settings → Display has it: the level while auto brightness
/// is off (saved on release, not on every step of the drag), and AUTO, the
/// same auto-brightness feature, with Settings' caption while it is on.
class _BrightnessRow extends ConsumerWidget {
  const _BrightnessRow({required this.style, required this.palette, required this.accent});
  final ShadeStyle style;
  final DashTheme palette;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final level = ref.watch(brightnessProvider);
    final auto = ref.watch(ridingSettingsProvider.select((s) => s.isOn(RidingFeature.autoBrightness)));
    final sensor = ref.watch(vehicleProvider.select((v) => v.ambientReading != null));
    final b = ref.read(brightnessProvider.notifier);
    return Container(
      key: const ValueKey('shade-brightness'),
      height: QuickShade.rowHeight,
      padding: const EdgeInsets.only(left: 20, right: 4),
      decoration: BoxDecoration(color: p.inkLift, borderRadius: BorderRadius.circular(style.radius)),
      child: Row(
        children: [
          SunIcon(color: accent, size: 30),
          const SizedBox(width: 16),
          Text('BRIGHTNESS', style: _label(style, 24, p.bone)),
          const SizedBox(width: 16),
          Expanded(
            child: auto
                ? Text(
                    autoBrightnessCaption(on: auto, sensor: sensor, level: level),
                    key: const ValueKey('shade-brightness-caption'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _label(style, 20, p.ash, weight: FontWeight.w400, spacing: 0.5),
                  )
                : SizedBox(
                    key: const ValueKey('shade-brightness-slider'),
                    height: DashTouch.min,
                    child: SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: accent,
                        inactiveTrackColor: p.slate,
                        thumbColor: p.bone,
                        overlayColor: accent.withValues(alpha: 0.15),
                        trackHeight: 8,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
                      ),
                      child: Slider(
                        value: level.toDouble(),
                        max: 100,
                        onChanged: (x) => b.set(x.round(), persist: false),
                        onChangeEnd: (x) => b.set(x.round()),
                      ),
                    ),
                  ),
          ),
          SizedBox(
            width: 88,
            child: Text('$level%', key: const ValueKey('shade-brightness-value'), textAlign: TextAlign.right, style: _label(style, 28, p.bone, spacing: 0)),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            key: const ValueKey('shade-auto'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              uiToggle('shade-auto', !auto);
              ref.read(ridingSettingsProvider.notifier).setFeature(RidingFeature.autoBrightness, !auto);
            },
            child: AnimatedContainer(
              duration: DashMotion.fast,
              width: 120,
              height: DashTouch.min,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: auto ? p.bone : p.slate, borderRadius: BorderRadius.circular(style.radius)),
              child: Text('AUTO', style: _label(style, 24, auto ? p.ink : p.bone)),
            ),
          ),
        ],
      ),
    );
  }
}
