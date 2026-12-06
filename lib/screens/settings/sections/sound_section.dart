import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/mock_provider.dart';
import '../../../state/sound_settings.dart';
import '../../../theme/colors.dart';
import '../../../theme/typography.dart';
import '../widgets.dart';
import '../../../theme/tokens.dart';

class SoundSection extends ConsumerWidget {
  const SoundSection({super.key, this.live});

  /// On the scooter only the controls HHMIS has a call for are shown: the
  /// preset (`INT_MODE_UPDATE`), Motor Sound and Chime Volume. The preset
  /// parameters and Sound Volume need the custom-sound transactions (server
  /// TX 21-24), and stock has no master mute; those stay mock-only. Defaults
  /// to [useAidlVehicle]; tests set it.
  final bool? live;

  static IconData iconFor(SoundPreset p) => switch (p) {
        SoundPreset.bolt => Icons.bolt_rounded,
        SoundPreset.vintage => Icons.speed_rounded,
        SoundPreset.eclipse => Icons.nightlight_round,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(soundSettingsProvider);
    final media = ref.watch(vehicleProvider.select((v) => v.volume));
    final n = ref.read(soundSettingsProvider.notifier);
    final params = s.presetParams;
    final live = this.live ?? useAidlVehicle;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Engine sound'),
        // Stock's only engine-sound control: every HHMIS mutes the sound at
        // motor volume 0 and plays it above (its Engine Sound switch reaches
        // nothing), so the slider is the switch and 0 reads Off.
        SliderRow(
          key: const ValueKey('motor-sound'),
          label: 'Motor Sound',
          value: s.motorVolume.toDouble(),
          display: s.motorSoundOn ? null : 'Off',
          onChanged: (x) => n.setMotorVolume(x.round()),
        ),
        Text(
          'The motor hum while riding. Slide it all the way down to turn it off',
          key: const ValueKey('motor-sound-note'),
          style: DashText.caption(20),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final p in SoundPreset.values) ...[
              Expanded(
                child: SettingsCard(
                  key: ValueKey('preset-${p.name}'),
                  height: 136,
                  selected: s.preset == p,
                  background: s.preset == p ? DashColors.bone.withValues(alpha: 0.06) : DashColors.inkLift,
                  onTap: () => n.setPreset(p),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(iconFor(p), size: 28, color: s.preset == p ? DashColors.bone : DashColors.ash),
                      const Spacer(),
                      Text(p.label, style: DashText.value(20)),
                      const SizedBox(height: 4),
                      Text(p.tagline, style: DashText.caption(18), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ),
              if (p != SoundPreset.values.last) const SizedBox(width: 16),
            ],
          ],
        ),
        const SizedBox(height: 20),
        if (live)
          Text(
            'Also sets the chime style, and the mood the stock dashboard opens in.',
            key: const ValueKey('sound-mood-note'),
            style: DashText.caption(18),
          ),
        if (!live)
        AnimatedSwitcher(
          duration: DashMotion.fast,
          switchInCurve: DashMotion.valueCurve,
          switchOutCurve: DashMotion.valueCurve,
          child: Column(
            key: ValueKey(s.preset),
            children: [
              for (var i = 0; i < params.length; i++)
                SliderRow(
                  key: ValueKey('param-${s.preset.name}-$i'),
                  label: params[i].$1,
                  value: params[i].$2.toDouble(),
                  onChanged: (x) => n.setPresetParam(i, x.round()),
                ),
            ],
          ),
        ),
        const SettingsDivider(),
        const SectionHeader('Volume'),
        if (!live)
          SliderRow(label: 'Sound Volume', value: s.soundVolume.toDouble(), onChanged: (x) => n.setSoundVolume(x.round())),
        // Stock's Sounds page has it; the same level as the volume popup.
        SliderRow(
          key: const ValueKey('media-volume'),
          label: 'Media Volume',
          value: media.toDouble(),
          onChanged: (x) => ref.read(vehicleProvider.notifier).setVolume(x.round(), announce: false),
        ),
        SliderRow(
          label: 'Chime Volume',
          value: s.chimeVolume.toDouble(),
          min: SoundSettingsNotifier.chimeFloor.toDouble(),
          onChanged: (x) => n.setChimeVolume(x.round()),
        ),
        if (s.chimeVolume <= SoundSettingsNotifier.chimeFloor)
          Text(
            'System sounds stay at ${SoundSettingsNotifier.chimeFloor}% or above',
            key: const ValueKey('chime-floor-note'),
            style: DashText.caption(18),
          ),
        if (!live) ...[
          ToggleRow(label: 'System Sound', value: s.systemSound, onChanged: n.setSystemSound, caption: 'Master mute for all sounds'),
          const SettingsDivider(),
          TextButtonLink('Reset to Defaults', key: const ValueKey('sound-reset'), onTap: n.reset),
        ],
      ],
    );
  }
}
