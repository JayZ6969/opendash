import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/active_theme.dart';
import '../../../state/apps_state.dart';
import '../../../state/shortcut_key.dart';
import '../../../state/theme_offer.dart';

import '../../../providers/mock_provider.dart';
import '../../../state/format_settings.dart';
import '../../../state/settings_state.dart';
import '../../../theme/colors.dart';
import '../../../theme/typography.dart';
import '../widgets.dart';
import '../../../theme/tokens.dart';
import 'theme_picker.dart';
import '../../../state/theme_state.dart';
import '../../../state/auto_brightness.dart';
import '../../../state/riding_settings.dart';

class DisplaySection extends ConsumerWidget {
  const DisplaySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = ref.watch(brightnessProvider);
    final autoBrightnessOn = ref.watch(ridingSettingsProvider.select((r) => r.isOn(RidingFeature.autoBrightness)));
    final levels = ref.watch(autoBrightnessProvider);
    final sensorDrives = ref.watch(vehicleProvider.select((v) => v.ambientReading != null));
    final auto = ref.watch(autoDarkModeProvider);
    final chosen = ref.watch(themeProvider);
    final styles = ref.watch(dayNightStylesProvider);
    final skin = ref.watch(activeSkinProvider);
    final use24 = ref.watch(use24HourProvider);
    final dateOrder = ref.watch(dateOrderProvider);
    final useMiles = ref.watch(useMilesProvider);
    final useF = ref.watch(useFahrenheitProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Screen'),
        ToggleRow(
          key: const ValueKey('display-autoBrightness'),
          label: RidingFeature.autoBrightness.label,
          // With a working sensor there is nothing more to set: what it is
          // doing is the caption. It used to follow the caption as a second
          // grey line 16 px lower, two sentences that read as one broken one.
          caption: autoBrightnessCaption(on: autoBrightnessOn, sensor: sensorDrives, level: brightness),
          value: autoBrightnessOn,
          onChanged: (on) => ref.read(ridingSettingsProvider.notifier).setFeature(RidingFeature.autoBrightness, on),
        ),
        if (!autoBrightnessOn)
          SliderRow(
            label: 'Brightness',
            value: brightness.toDouble(),
            display: '$brightness%',
            onChanged: (x) => ref.read(brightnessProvider.notifier).set(x.round(), persist: false),
            onChangeEnd: (x) => ref.read(brightnessProvider.notifier).set(x.round()),
          )
        else if (!sensorDrives) ...[
          SliderRow(
            key: const ValueKey('auto-brightness-day'),
            label: 'Day brightness',
            value: levels.day.toDouble(),
            display: '${levels.day}%',
            onChanged: (x) => ref.read(autoBrightnessProvider.notifier).setDay(x.round(), commit: false),
            onChangeEnd: (x) => ref.read(autoBrightnessProvider.notifier).setDay(x.round()),
          ),
          SliderRow(
            key: const ValueKey('auto-brightness-night'),
            label: 'Night brightness',
            value: levels.night.toDouble(),
            display: '${levels.night}%',
            onChanged: (x) => ref.read(autoBrightnessProvider.notifier).setNight(x.round(), commit: false),
            onChangeEnd: (x) => ref.read(autoBrightnessProvider.notifier).setNight(x.round()),
          ),
          _BrightnessNote('Now $brightness%. The screen moves between the two around sunrise and in the hour before sunset.'),
        ],
        const SettingsDivider(),
        const SectionHeader('Theme'),
        const ThemeList(),
        if (skin.id != 'classic')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: GestureDetector(
              key: const ValueKey('theme-guide-replay'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ref.read(settingsScreenOpenProvider.notifier).close();
                ref.read(themeGuideProvider.notifier).replay();
              },
              child: SizedBox(
                height: DashTouch.row,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Show where things are on ${skin.name}', style: DashText.value(20, color: DashColors.bone)),
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        // With the theme: what sits on the dashboard is chosen here.
        const SectionHeader('Shortcut key'),
        const _ShortcutChoice(),
        const SizedBox(height: 24),
        // Above the styles, because it decides how they are offered: one
        // choice, or one for the day and one for the night.
        const SectionHeader('Auto theme'),
        ChipRow<AutoThemeMode>(
          key: const ValueKey('auto-theme-mode'),
          options: AutoThemeMode.values,
          value: auto.mode,
          label: (m) => m.label,
          onSelected: ref.read(autoDarkModeProvider.notifier).setMode,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(
            switch (auto.mode) {
              AutoThemeMode.off => 'The style you pick stays until you change it.',
              AutoThemeMode.timeBased => 'The day style from "Light after", the night style from "Dark after".',
              AutoThemeMode.ambientSensor => "The scooter's light sensor decides: the day style in daylight, the night style when it gets dark.",
            },
            key: const ValueKey('auto-theme-description'),
            style: DashText.caption(18, color: DashColors.ash),
          ),
        ),
        // The choice stays the rider's; this only says what the sensor is
        // doing on this scooter.
        if (auto.mode == AutoThemeMode.ambientSensor && !ref.watch(vehicleProvider.select((v) => v.ambientUsable)))
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              "This scooter's light sensor hasn't shown usable readings yet. Time-based follows the clock instead.",
              key: const ValueKey('auto-theme-sensor-note'),
              style: DashText.caption(18, color: DashColors.warning),
            ),
          ),
        AnimatedSize(
          duration: DashMotion.fast,
          curve: DashMotion.valueCurve,
          alignment: Alignment.topLeft,
          child: auto.mode != AutoThemeMode.timeBased
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Row(
                    children: [
                      TimeStepField(
                        label: 'Dark after',
                        value: auto.darkAfter,
                        onChanged: ref.read(autoDarkModeProvider.notifier).setDarkAfter,
                      ),
                      const SizedBox(width: 24),
                      TimeStepField(
                        label: 'Light after',
                        value: auto.lightAfter,
                        onChanged: ref.read(autoDarkModeProvider.notifier).setLightAfter,
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 24),
        if (auto.mode == AutoThemeMode.off || !skin.hasDay) ...[
          const SectionHeader('Style'),
          if (auto.mode != AutoThemeMode.off)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('${skin.name} has no day palette: it looks the same by day and by night.',
                  key: const ValueKey('no-day-note'), style: DashText.caption(18, color: DashColors.ash)),
            ),
          StyleCards(
            key: const ValueKey('styles-all'),
            styles: [for (final p in skin.palettes) p.palette],
            selected: chosen.name,
            onPick: ref.read(themeProvider.notifier).setTheme,
          ),
        ] else ...[
          const SectionHeader('Day style'),
          StyleCards(
            key: const ValueKey('styles-day'),
            styles: [for (final p in skin.palettes) if (p.palette.isLight) p.palette],
            selected: styles.day.name,
            onScreen: chosen.isLight ? chosen.name : null,
            onPick: ref.read(dayNightStylesProvider.notifier).setDay,
          ),
          const SizedBox(height: 24),
          const SectionHeader('Night style'),
          StyleCards(
            key: const ValueKey('styles-night'),
            styles: [for (final p in skin.palettes) if (!p.palette.isLight) p.palette],
            selected: styles.night.name,
            onScreen: chosen.isLight ? null : chosen.name,
            onPick: ref.read(dayNightStylesProvider.notifier).setNight,
          ),
        ],
        const SizedBox(height: 24),
        const SectionHeader('Custom accents'),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('For the style on screen now.', style: DashText.caption(18, color: DashColors.ash)),
        ),
        const AccentPicker(),
        // Set once and left alone, so they sit under the theme, which the
        // rider comes here to change.
        const SettingsDivider(),
        const SectionHeader('Formats'),
        Text('Time format', style: DashText.caption(18)),
        const SizedBox(height: 8),
        ChipRow<bool>(
          key: const ValueKey('time-format'),
          options: const [false, true],
          value: use24,
          label: (v) => v ? '24-hour' : '12-hour',
          onSelected: ref.read(use24HourProvider.notifier).set,
        ),
        const SizedBox(height: 16),
        Text('Lock screen date', style: DashText.caption(18)),
        const SizedBox(height: 8),
        ChipRow<DateOrder>(
          key: const ValueKey('date-format'),
          options: DateOrder.values,
          value: dateOrder,
          label: (o) => o.label,
          onSelected: ref.read(dateOrderProvider.notifier).set,
        ),
        const SizedBox(height: 16),
        Text('Distance', style: DashText.caption(18)),
        const SizedBox(height: 8),
        ChipRow<bool>(
          key: const ValueKey('distance-unit'),
          options: const [false, true],
          value: useMiles,
          label: distanceUnit,
          onSelected: ref.read(useMilesProvider.notifier).set,
        ),
        const SizedBox(height: 16),
        Text('Temperature', style: DashText.caption(18)),
        const SizedBox(height: 8),
        ChipRow<bool>(
          key: const ValueKey('temp-unit'),
          options: const [false, true],
          value: useF,
          label: tempUnit,
          onSelected: ref.read(useFahrenheitProvider.notifier).set,
        ),
      ],
    );
  }
}

/// The app on the dashboard's shortcut key, each choice saying whether it is
/// on the head unit; one that is not may still be chosen (the key offers to
/// get it).
class _ShortcutChoice extends ConsumerWidget {
  const _ShortcutChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(shortcutAppProvider);
    final status = ref.watch(appManagerProvider);
    final skin = ref.watch(activeSkinProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipRow<String>(
          key: const ValueKey('shortcut-key-choice'),
          options: [for (final a in shortcutChoices) a.id, shortcutNone],
          value: shown?.id ?? shortcutNone,
          label: (id) {
            if (id == shortcutNone) return 'None';
            final a = shortcutChoices.firstWhere((a) => a.id == id);
            // Two apps can share a plain name (Brave and DuckDuckGo are both
            // "Browser"): the picker says which.
            final twin = shortcutChoices.where((o) => o.name == a.name).length > 1;
            final name = twin ? '${a.name} (${a.appName})' : a.name;
            return (status[id]?.present ?? false) ? name : '$name, not installed';
          },
          onSelected: ref.read(shortcutChoiceProvider.notifier).choose,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(
            'One tap on the dashboard, ${skin.id == 'classic' ? 'beside the trunk' : 'in the bottom row'}. '
            '${_andList([for (final a in shortcutChoices) if (a.usableWhileRiding) a.name])} open on the move too, the others when stopped.',
            key: const ValueKey('shortcut-key-description'),
            style: DashText.caption(18, color: DashColors.ash),
          ),
        ),
      ],
    );
  }
}

String _andList(List<String> names) =>
    names.length < 2 ? names.join() : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

class _BrightnessNote extends StatelessWidget {
  const _BrightnessNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('auto-brightness-note'),
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: DashText.caption(18, color: DashColors.ash)),
      );
}
