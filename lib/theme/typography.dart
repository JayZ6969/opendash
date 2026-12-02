import 'package:flutter/painting.dart';

import 'colors.dart';

/// Text size floors, in design pixels. On a 7 inch panel a design pixel is
/// about 0.12 mm; 20 design pixels become 12.5 raster pixels on an 800×480
/// panel. This is a conservative baseline, not a substitute for legibility
/// checks at the rider's viewing distance.
abstract final class DashType {
  /// Anything, on any screen.
  static const floor = 20.0;

  /// A word shown on the dashboard on the move: a caption or a unit.
  static const ridingLabel = 20.0;

  /// A number or a message read on the move.
  static const ridingValue = 26.0;
}

abstract final class DashText {
  static const family = 'Archivo';

  static TextStyle _style({
    required double size,
    double weight = 500,
    double width = 100,
    Color? color,
    double letterSpacing = 0,
    double height = 1.0,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      color: color ?? DashColors.bone,
      height: height,
      letterSpacing: letterSpacing,
      fontVariations: [
        FontVariation('wght', weight),
        FontVariation('wdth', width),
      ],
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  // The gauge styles are read every animation frame, so their variation
  // lists are built once; only the theme colour is applied per access.
  static final TextStyle _speedBase = _style(size: 196, weight: 600, width: 125, letterSpacing: -6);
  static final TextStyle _socBase = _style(size: 72, weight: 600, width: 125, letterSpacing: -2);
  static final TextStyle _socUnitBase = _style(size: 24, weight: 500, width: 100);
  static final TextStyle _scaleBase = _style(size: 24, weight: 500, width: 88);
  static final TextStyle _clockBase = _style(size: 34, weight: 500, width: 100, letterSpacing: 1);

  static TextStyle get speed => _speedBase.copyWith(color: DashColors.bone);
  static TextStyle get soc => _socBase.copyWith(color: DashColors.bone);
  static TextStyle get socUnit => _socUnitBase.copyWith(color: DashColors.ash);

  static TextStyle value(double size, {Color? color}) {
    final readableSize = size < DashType.floor ? DashType.floor : size;
    return _style(size: readableSize, weight: 500, width: 100, color: color ?? DashColors.bone, letterSpacing: -readableSize * 0.02);
  }

  static TextStyle caption(double size, {Color? color}) {
    final readableSize = size < DashType.floor ? DashType.floor : size;
    return _style(size: readableSize, weight: 400, width: 100, color: color ?? DashColors.ash);
  }

  static TextStyle mode(Color color, {double size = 30}) {
    final readableSize = size < DashType.floor ? DashType.floor : size;
    return _style(size: readableSize, weight: 600, width: 112, color: color, letterSpacing: readableSize * 0.18);
  }

  static TextStyle get scale => _scaleBase.copyWith(color: DashColors.ash);

  static TextStyle get clock => _clockBase.copyWith(color: DashColors.bone);

  static TextStyle title(double size, {Color? color}) {
    final readableSize = size < DashType.floor ? DashType.floor : size;
    return _style(size: readableSize, weight: 600, width: 105, color: color ?? DashColors.bone, letterSpacing: -readableSize * 0.01);
  }
}
