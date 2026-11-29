import 'dart:ui' show Color;

import '../../models/vehicle_data.dart' show DriveMode;
import '../../theme/dash_theme.dart';

/// What a cluster is told, already decided by core: the rider's units, what
/// is stale, what is unknown (null, drawn as a dash, never a false 0), which
/// word a state goes by. A theme only draws these.

enum HeroKind { speed, park, reverse, hold }

/// The state word under or beside the speed.
enum StateWord { reverse, parkAssist, cruise, hillHold, ready, parked, noData }

class HeroView {
  const HeroView({required this.kind, required this.text, required this.unit, required this.stale, this.word, this.wordText});
  final HeroKind kind;

  /// The speed in the rider's unit, or P, R or H; a dash when stale.
  final String text;
  final String unit;
  final bool stale;
  final StateWord? word;
  final String? wordText;

  @override
  bool operator ==(Object other) =>
      other is HeroView && other.kind == kind && other.text == text && other.unit == unit && other.stale == stale && other.word == word && other.wordText == wordText;
  @override
  int get hashCode => Object.hash(kind, text, unit, stale, word, wordText);
}

class PowerView {
  const PowerView({required this.kw, required this.fraction, required this.regen});
  final double kw;

  /// -1..1 of what this scooter has reported as its peaks (`VehicleData.peaks`).
  final double fraction;
  final bool regen;

  @override
  bool operator ==(Object other) => other is PowerView && other.kw == kw && other.fraction == fraction && other.regen == regen;
  @override
  int get hashCode => Object.hash(kw, fraction, regen);
}

enum ModeKind { drive, custom, reverse, parked, charging }

class ModeView {
  const ModeView({required this.kind, required this.label, this.mode, required this.changeable});
  final ModeKind kind;
  final String label;
  final DriveMode? mode;

  /// The mode picker may open now: a stop, motor on, not reverse.
  final bool changeable;

  /// The mode's own colour in [p], not the live accent: cruise turns the
  /// accent green, and NORMAL lit green would read as ECO.
  Color colorIn(DashPalette p) => switch (kind) {
        ModeKind.drive => p.accentFor(mode!),
        ModeKind.custom => p.custom,
        ModeKind.reverse => p.warning,
        ModeKind.parked => p.parked,
        ModeKind.charging => p.charging,
      };

  @override
  bool operator ==(Object other) => other is ModeView && other.kind == kind && other.label == label && other.mode == mode && other.changeable == changeable;
  @override
  int get hashCode => Object.hash(kind, label, mode, changeable);
}

enum Level { normal, warning, critical }

class BatteryView {
  const BatteryView({required this.soc, required this.level, required this.charging});
  final int? soc;
  final Level level;
  final bool charging;

  @override
  bool operator ==(Object other) => other is BatteryView && other.soc == soc && other.level == level && other.charging == charging;
  @override
  int get hashCode => Object.hash(soc, level, charging);
}

class RangeView {
  const RangeView({required this.value, required this.unit, required this.approx, required this.limp});
  final int? value;
  final String unit;
  final bool approx;
  final bool limp;

  @override
  bool operator ==(Object other) => other is RangeView && other.value == value && other.unit == unit && other.approx == approx && other.limp == limp;
  @override
  int get hashCode => Object.hash(value, unit, approx, limp);
}

class RideView {
  const RideView({
    required this.trip,
    required this.odo,
    required this.distanceUnit,
    required this.motor,
    required this.motorLevel,
    required this.pack,
    required this.packLevel,
    required this.tempUnit,
  });
  final String trip;
  final String odo;
  final String distanceUnit;
  final String? motor;
  final Level motorLevel;
  final String? pack;
  final Level packLevel;
  final String tempUnit;

  @override
  bool operator ==(Object other) =>
      other is RideView &&
      other.trip == trip &&
      other.odo == odo &&
      other.distanceUnit == distanceUnit &&
      other.motor == motor &&
      other.motorLevel == motorLevel &&
      other.pack == pack &&
      other.packLevel == packLevel &&
      other.tempUnit == tempUnit;
  @override
  int get hashCode => Object.hash(trip, odo, distanceUnit, motor, motorLevel, pack, packLevel, tempUnit);
}

class NavView {
  const NavView({required this.active, required this.instruction, required this.distance, required this.eta, required this.total});
  final bool active;
  final String instruction;
  final String distance;
  final String eta;
  final String total;

  @override
  bool operator ==(Object other) =>
      other is NavView && other.active == active && other.instruction == instruction && other.distance == distance && other.eta == eta && other.total == total;
  @override
  int get hashCode => Object.hash(active, instruction, distance, eta, total);
}

class MediaView {
  const MediaView({required this.hasTrack, required this.title, required this.subtitle, required this.playing, required this.progress});
  final bool hasTrack;
  final String title;

  /// The artist, or what the phone link is doing. Never the phone's name.
  final String subtitle;
  final bool playing;
  final double progress;

  @override
  bool operator ==(Object other) =>
      other is MediaView && other.hasTrack == hasTrack && other.title == title && other.subtitle == subtitle && other.playing == playing && other.progress == progress;
  @override
  int get hashCode => Object.hash(hasTrack, title, subtitle, playing, progress);
}

/// A colour for a [Level] in [p], with [normal] for the calm case.
Color levelColor(Level l, DashPalette p, Color normal) => switch (l) {
      Level.normal => normal,
      Level.warning => p.warning,
      Level.critical => p.critical,
    };
