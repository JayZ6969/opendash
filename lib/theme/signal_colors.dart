import 'package:flutter/painting.dart';

import 'colors.dart';

/// The lamp tell-tales' colours, fixed by ISO 2575 (which UNECE R121 and
/// FMVSS 101 take up) whatever the theme or palette: turn signals and
/// hazard green, low beam and position lamps green, high beam blue.
///
/// Not palette roles. The turn arrows used to wear the palette's warning
/// amber, the colour the same standard gives to cautions; on Apex, whose
/// face is orange throughout, riders could not pick them out. The high beam
/// wore the NORMAL accent, amber in Ember and Carbon GT.
///
/// One shade for a dark ground and one for a light ground, each 4.5:1 or
/// better on every palette's ink (`test/signal_colors_test.dart`).
abstract final class SignalColors {
  static const _greenNight = Color(0xFF2EDB5B);
  static const _greenDay = Color(0xFF0E7530);
  static const _blueNight = Color(0xFF4A93FF);
  static const _blueDay = Color(0xFF1452C2);

  static Color green({required bool light}) => light ? _greenDay : _greenNight;
  static Color blue({required bool light}) => light ? _blueDay : _blueNight;

  static Color turnFor({required bool light}) => green(light: light);
  static Color lowBeamFor({required bool light}) => green(light: light);
  static Color highBeamFor({required bool light}) => blue(light: light);

  /// For the palette in use.
  static Color get turn => turnFor(light: DashColors.current.isLight);
  static Color get lowBeam => lowBeamFor(light: DashColors.current.isLight);
  static Color get highBeam => highBeamFor(light: DashColors.current.isLight);
}
