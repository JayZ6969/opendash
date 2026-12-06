import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/platform_provider.dart';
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

  /// Stock's fourth mood, which OpenDash has no card for.
  static const careMoodId = 3;
}

/// Engine sound preset and volumes. The preset, Motor Sound and Chime Volume
/// go to HHMIS and the two volumes follow the vehicle's stored levels.
class SoundSettings {
  const SoundSettings({
    this.preset = SoundPreset.bolt,
    this.motorVolume = 50,
    this.chimeVolume = 60,
    this.care = false,
  });

  final SoundPreset preset;
  final int motorVolume;
  final int chimeVolume;

  /// The scooter reports Care (mood 3): no preset is selected and none is
  /// sent until the rider picks one.
  final bool care;

  /// Every HHMIS switches the engine sound off at motor volume 0 and on above
  /// it (`SettingsServerConnection.setMotorVolume`); stock's Motor Sound
  /// slider is the only control, so the slider at 0 is off.
  bool get motorSoundOn => SoundSettingsNotifier.vehicleLevel(motorVolume) > 0;

  SoundSettings copyWith({
    SoundPreset? preset,
    int? motorVolume,
    int? chimeVolume,
    bool? care,
  }) =>
      SoundSettings(
        preset: preset ?? this.preset,
        motorVolume: motorVolume ?? this.motorVolume,
        chimeVolume: chimeVolume ?? this.chimeVolume,
        care: care ?? this.care,
      );

  @override
  bool operator ==(Object other) =>
      other is SoundSettings &&
      other.preset == preset &&
      other.motorVolume == motorVolume &&
      other.chimeVolume == chimeVolume &&
      other.care == care;

  @override
  int get hashCode => Object.hash(preset, motorVolume, chimeVolume, care);

  Map<String, Object> toJson() => {
        'preset': preset.name,
        'motorVolume': motorVolume,
        'chimeVolume': chimeVolume,
        'care': care,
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
      care: map['care'] == true,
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
    _set(state.copyWith(preset: p, care: false));
    ref.read(vehicleProvider.notifier).setSoundMood(p.moodId);
  }

  /// The mood the scooter stores (`INT_PROFILE_MODE_UPDATE`, stock
  /// `Constants.MoodsType`). The vehicle wins and nothing is sent back; an
  /// id stock does not have changes nothing.
  void mirrorMood(int id) {
    final preset = SoundPreset.values.where((p) => p.moodId == id).firstOrNull;
    final next = id == SoundPreset.careMoodId
        ? state.copyWith(care: true)
        : preset == null
        ? state
        : state.copyWith(preset: preset, care: false);
    if (next != state) _set(next);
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

  /// The vehicle's stored levels (HHMIS callback TX 10 / 11, 0-7).
  int? _storedMotor;
  int? _storedChime;

  /// The vehicle's stored levels arrived (HHMIS callback TX 10 / 11, 0-7).
  /// Nothing is sent back, except the one resync of [_readStreams].
  void mirrorVehicle({int? motorLevel, int? chimeLevel}) {
    if (motorLevel != null) {
      _storedMotor = motorLevel.clamp(0, 7);
      _motorLevel = _storedMotor! * 2;
    }
    if (chimeLevel != null) {
      _storedChime = chimeLevel.clamp(0, 7);
      _chimeLevel = _storedChime! * 2;
    }
    _readStreams('echo', motor: motorLevel == null ? null : percentOfStored(motorLevel));
  }

  /// Settings → Sound is on screen.
  void readStreams() => _readStreams('page');

  /// [stream] of [max] on the stored 0-7 scale. HHMIS sets the stream to
  /// the stored level on 4.6.14 and 5.0.x (max 7) and to the 0-15 it was
  /// sent on 7.1.30, so the share of the stream's own max is what compares.
  static int streamSteps(int stream, int max) => (stream.clamp(0, max) * 7 / max).round();

  /// The chimes play on Android's notification stream, which HHMIS sets
  /// only when it is sent a level: the stored level and what the rider
  /// hears can differ (2026-12-06, a Gen 1 on 5.0.2 played them at full
  /// volume with 3 of 7 stored). The slider shows the stream, and once per
  /// bind the stored level is sent again so HHMIS puts the stream back.
  /// The motor's alarm stream is only read: HHMIS ducks the engine sound
  /// for calls and media, and 7.1.30 no longer sets it at all.
  void _readStreams(String why, {int? motor}) {
    final streams = ref.read(platformServiceProvider).soundStreams();
    final stored = _storedChime;
    final stream = streams['chime'];
    final max = streams['chime_max'];
    int? chime = stored == null ? null : percentOfStored(stored);
    if (streams.isNotEmpty) {
      final known = stored != null && stream != null && max != null && max > 0;
      final steps = known ? streamSteps(stream, max) : null;
      if (known && steps != stored) chime = (stream.clamp(0, max) * 100 / max).round();
      logEvent('sound', 'chime_stream', {
        'why': why,
        'stored': stored,
        'stream': stream,
        'stream_max': max,
        'shown': chime,
        'motor_stored': _storedMotor,
        'motor_stream': streams['motor'],
        'motor_stream_max': streams['motor_max'],
      });
      if (known && (steps! - stored).abs() > 1) _resyncChime(stored, stream, max);
    }
    final next = state.copyWith(motorVolume: motor, chimeVolume: chime);
    if (next != state) _set(next);
  }

  void _resyncChime(int stored, int stream, int max) {
    final data = {'stored': stored, 'stream': stream, 'stream_max': max};
    // Stock never lets the rider store less; raising it would not be the
    // rider's level either.
    if (percentOfStored(stored) < chimeFloor) {
      logEvent('sound', 'chime_resync', {...data, 'sent': false, 'why': 'below_floor'});
      return;
    }
    final held = ref.read(vehicleProvider.notifier).resyncChimeVolume(stored * 2);
    if (held == 'done') return;
    logEvent('sound', 'chime_resync', {...data, 'sent': held == null, 'why': ?held});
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
    // What HHMIS will store and echo, so a resync before the echo cannot
    // put back the level the rider just left.
    _storedChime = (level / 2).round();
    ref.read(vehicleProvider.notifier).setChimeVolume(level);
  }
}
