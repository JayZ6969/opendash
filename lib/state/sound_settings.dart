import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/prefs_service.dart';
import 'riding_lockout.dart';
import '../services/analytics_logger.dart';

enum SoundPreset {
  bolt('Bolt', 'Aggressive & digital', 2),
  vintage('Vintage', 'Classic motor feel', 1),
  eclipse('Eclipse', 'Futuristic & smooth', 0);

  const SoundPreset(this.label, this.tagline, this.moodId);
  final String label;
  final String tagline;

  /// Stock `Constants.Moods`, the value of ClientCmd `INT_MODE_UPDATE`.
  final int moodId;
}

/// Engine sound preset and volumes. The preset, Motor Sound and Chime Volume
/// go to HHMIS and the two volumes follow the vehicle's stored levels.
class SoundSettings {
  const SoundSettings({
    this.preset = SoundPreset.bolt,
    this.motorVolume = 50,
    this.chimeVolume = 60,
  });

  final SoundPreset preset;
  final int motorVolume;
  final int chimeVolume;

  /// Every HHMIS switches the engine sound off at motor volume 0 and on above
  /// it (`SettingsServerConnection.setMotorVolume`); stock's Motor Sound
  /// slider is the only control, so the slider at 0 is off.
  bool get motorSoundOn => SoundSettingsNotifier.vehicleLevel(motorVolume) > 0;

  SoundSettings copyWith({
    SoundPreset? preset,
    int? motorVolume,
    int? chimeVolume,
  }) =>
      SoundSettings(
        preset: preset ?? this.preset,
        motorVolume: motorVolume ?? this.motorVolume,
        chimeVolume: chimeVolume ?? this.chimeVolume,
      );

  @override
  bool operator ==(Object other) =>
      other is SoundSettings && other.preset == preset && other.motorVolume == motorVolume && other.chimeVolume == chimeVolume;

  @override
  int get hashCode => Object.hash(preset, motorVolume, chimeVolume);

  Map<String, Object> toJson() => {
        'preset': preset.name,
        'motorVolume': motorVolume,
        'chimeVolume': chimeVolume,
      };

  /// Field by field, so one bad value keeps the others.
  factory SoundSettings.fromPrefs() {
    const d = SoundSettings();
    final raw = PrefsService.getString(PrefsKeys.sound, '');
    if (raw.isEmpty) return d;
    Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      return d;
    }
    if (json is! Map) return d;
    final map = json;
    int level(String key, int fallback) {
      final v = map[key];
      return v is int ? v.clamp(0, 100) : fallback;
    }
    final preset = SoundPreset.values.cast<SoundPreset?>().firstWhere((p) => p!.name == map['preset'], orElse: () => null);
    return SoundSettings(
      preset: preset ?? d.preset,
      motorVolume: level('motorVolume', d.motorVolume),
      chimeVolume: level('chimeVolume', d.chimeVolume),
    );
  }
}

final soundSettingsProvider =
    NotifierProvider<SoundSettingsNotifier, SoundSettings>(SoundSettingsNotifier.new);

class SoundSettingsNotifier extends Notifier<SoundSettings> {
  @override
  SoundSettings build() => SoundSettings.fromPrefs();

  void _set(SoundSettings next) {
    logSettingsChange('sound', state.toJson().toString(), next.toJson().toString());
    state = next;
    PrefsService.setString(PrefsKeys.sound, jsonEncode(next.toJson()));
  }

  /// What reaches the scooter waits for a standstill, whatever the screen does.
  bool get _refused =>
      refuseUnlessStopped(ref, ref.read(vehicleProvider), 'sound', 'Stop to change the sounds');

  void setPreset(SoundPreset p) {
    if (_refused) return;
    _set(state.copyWith(preset: p));
    ref.read(vehicleProvider.notifier).setSoundMood(p.moodId);
  }

  /// Stock's slider scale for `updateMotorVolume` / `updateChimeVolume`;
  /// HHMIS halves it to the 0-7 stream level it stores and reports back.
  static const vehicleSteps = 14;

  static int vehicleLevel(int percent) => (percent.clamp(0, 100) * vehicleSteps / 100).round();
  static int percentOfStored(int level) => (level.clamp(0, 7) * 100 / 7).round();

  /// Stock's System Sounds slider stops here and says "System sounds
  /// cannot be set below 40%" (both builds: `SoundSettings_New`,
  /// `SystemChimeSounds/WarningContainer`). Below it the lock, unlock and
  /// indicator chimes go quiet (seen dragged to 1 on a MoveOS 5 scooter). A lower level the vehicle reports is shown as it is.
  static const chimeFloor = 40;

  /// Last level sent or reported per volume, so a drag sends one call per
  /// step of the vehicle's scale rather than one per pixel.
  int? _motorLevel;
  int? _chimeLevel;

  /// The vehicle's stored levels (HHMIS callback TX 10 / 11, 0-7). The
  /// vehicle wins and nothing is sent back.
  void mirrorVehicle({int? motorLevel, int? chimeLevel}) {
    if (motorLevel != null) _motorLevel = motorLevel.clamp(0, 7) * 2;
    if (chimeLevel != null) _chimeLevel = chimeLevel.clamp(0, 7) * 2;
    final motor = motorLevel == null ? null : percentOfStored(motorLevel);
    final next = state.copyWith(
      motorVolume: motor,
      chimeVolume: chimeLevel == null ? null : percentOfStored(chimeLevel),
    );
    if (next != state) _set(next);
  }

  void setMotorVolume(int v) {
    if (_refused) return;
    final percent = v.clamp(0, 100);
    _set(state.copyWith(motorVolume: percent));
    final level = vehicleLevel(v);
    if (level == _motorLevel) return;
    _motorLevel = level;
    ref.read(vehicleProvider.notifier).setMotorVolume(level);
  }

  void setChimeVolume(int v) {
    if (_refused) return;
    final percent = v.clamp(chimeFloor, 100);
    _set(state.copyWith(chimeVolume: percent));
    final level = vehicleLevel(percent);
    if (level == _chimeLevel) return;
    _chimeLevel = level;
    ref.read(vehicleProvider.notifier).setChimeVolume(level);
  }
}
