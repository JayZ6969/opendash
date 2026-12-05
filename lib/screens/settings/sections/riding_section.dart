import 'dart:async';

import 'custom_ride_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/vehicle_data.dart';
import '../../../state/format_settings.dart';
import '../../../state/riding_settings.dart';
import '../widgets.dart';
import '../../../theme/colors.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../state/scooter_capabilities.dart';

class RidingSection extends ConsumerWidget {
  const RidingSection({super.key});

  /// Sixteen toggles in one list were hard to scan. A feature the scooter
  /// reports as not available drops out of its group.
  static const groups = [
    ('Braking & Stability', [RidingFeature.adaptivePowerBoost, RidingFeature.hillHold]),
    // The auto-lock sub-toggle is rendered below the Safety group.
    ('Safety', [RidingFeature.fallDetection, RidingFeature.tamper, RidingFeature.motorCutOff, RidingFeature.sideStandCutOff]),
    ('Lights', [RidingFeature.smartHeadlight, RidingFeature.smartDrl, RidingFeature.autoHeadlight, RidingFeature.takeMeHome]),
    // Auto brightness is in Display, next to the brightness levels it sets.
    ('Convenience', [RidingFeature.proximityUnlock, RidingFeature.autoTurnOff, RidingFeature.vacationMode, RidingFeature.predictedRange]),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(ridingSettingsProvider);
    final useMiles = ref.watch(useMilesProvider);
    final n = ref.read(ridingSettingsProvider.notifier);
    final scooter = ref.watch(scooterCapabilitiesProvider);

    Widget sub(RidingFeature f, Widget child) => AnimatedSize(
          duration: DashMotion.fast,
          curve: DashMotion.valueCurve,
          alignment: Alignment.topLeft,
          child: s.isOn(f)
              ? Padding(padding: const EdgeInsets.only(left: 16, bottom: 8), child: child)
              : const SizedBox.shrink(),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CustomRideCard(),
        const SectionHeader('Speed limit'),
        ToggleRow(
          key: const ValueKey('riding-speedLimit'),
          label: 'Speed limit warning',
          value: s.speedLimitEnabled,
          onChanged: n.setSpeedLimitEnabled,
        ),
        AnimatedSize(
          duration: DashMotion.fast,
          curve: DashMotion.valueCurve,
          alignment: Alignment.topLeft,
          child: !s.speedLimitEnabled
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 8),
                  child: SliderRow(
                    label: 'Speed limit',
                    value: s.speedLimit.toDouble(),
                    min: 30,
                    max: 120,
                    divisions: 90,
                    display: '${toDisplayDistance(s.speedLimit, useMiles)} ${speedUnit(useMiles)}',
                    onChanged: (x) => n.setSpeedLimit(x.round(), commit: false),
                    onChangeEnd: (x) => n.setSpeedLimit(x.round()),
                  ),
                ),
        ),
        for (final (header, features) in RidingSection.groups) ...[
          SectionHeader(header, key: ValueKey('riding-group-${features.first.name}')),
          // REGEN_SETTINGS_UPDATE carries a mode, not a level; Off is a mode
          // of its own, so there is no separate regen on/off toggle.
          if (header == 'Braking & Stability' && scooter.regenModes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Regenerative braking', style: DashText.caption(20, color: DashColors.bone)),
                  const SizedBox(height: 8),
                  ChipRow<RegenMode>(
                    key: const ValueKey('riding-regenMode'),
                    options: RegenMode.values,
                    value: s.regenMode,
                    label: (m) => m.label,
                    onSelected: n.setRegenMode,
                  ),
                ],
              ),
            ),
          for (final f in features.where(scooter.feature)) ...[
            ToggleRow(
              key: ValueKey('riding-${f.name}'),
              label: f.label,
              caption: f == RidingFeature.sideStandCutOff && s.standBypassIgnored
                  ? "This scooter ignored the bypass last time: the stand still stopped it. Try again if its software has changed."
                  : f.caption,
              value: s.isOn(f),
              onChanged: (on) => n.setFeature(f, on),
            ),
            if (f == RidingFeature.hillHold && scooter.sends('HILL_HOLD_CALIBRATION_REQ'))
              sub(f, _CalibrateButton(onConfirmed: n.calibrateHillHold)),
            if (f == RidingFeature.tamper)
              sub(
                f,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sensitivity', style: DashText.caption(20, color: DashColors.bone)),
                    const SizedBox(height: 8),
                    ChipRow<DetectionSensitivity>(
                      key: const ValueKey('riding-sensitivity'),
                      options: DetectionSensitivity.values,
                      value: s.detectionSensitivity,
                      label: (d) => d.label,
                      onSelected: n.setDetectionSensitivity,
                    ),
                  ],
                ),
              ),
          ],
          if (header == 'Safety') ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Alarm sound', style: DashText.caption(20, color: DashColors.bone)),
                  const SizedBox(height: 8),
                  ChipRow<AlarmSound>(
                    key: const ValueKey('riding-alarmSound'),
                    options: AlarmSound.values,
                    value: s.alarmSound,
                    label: (a) => a.label,
                    onSelected: n.setAlarmSound,
                  ),
                ],
              ),
            ),
            // Auto-lock on side-stand drop is hidden for the public beta:
            // the tested firmware did not act on its Lock_Now
            // (`RidingSettings.autoLockEnabled`).
          ],
        ],
      ],
    );
  }
}

/// Stock's calibration screens end in one request; a calibration taken on a
/// slope makes hill hold worse, so the first tap only says what is needed.
class _CalibrateButton extends StatefulWidget {
  const _CalibrateButton({required this.onConfirmed});
  final VoidCallback onConfirmed;

  @override
  State<_CalibrateButton> createState() => _CalibrateButtonState();
}

class _CalibrateButtonState extends State<_CalibrateButton> {
  static const _confirmFor = Duration(seconds: 5);
  Timer? _armed;

  @override
  void dispose() {
    _armed?.cancel();
    super.dispose();
  }

  void _tap() {
    if (_armed != null) {
      _armed!.cancel();
      setState(() => _armed = null);
      widget.onConfirmed();
      return;
    }
    setState(() => _armed = Timer(_confirmFor, () => mounted ? setState(() => _armed = null) : null));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_armed != null) ...[
            Text('Park the scooter on level ground first', style: DashText.caption(20)),
            const SizedBox(height: 8),
          ],
          PrimaryButton(
            _armed == null ? 'Calibrate hill hold' : 'Tap again to calibrate',
            key: const ValueKey('riding-hillHoldCalibrate'),
            onTap: _tap,
          ),
        ],
      );
}
