import '../theme_pack/palette_check.dart';
import 'dash_theme.dart';

PackColors packColorsOf(DashTheme t) => PackColors(
      light: t.isLight,
      ink: t.ink,
      inkLift: t.inkLift,
      bone: t.bone,
      ash: t.ash,
      slate: t.slate,
      eco: t.eco,
      normal: t.normal,
      sport: t.sport,
      hyper: t.hyper,
      charging: t.charging,
      parked: t.parked,
      critical: t.critical,
      warning: t.warning,
      brand: t.brand,
      diyColor: t.diyColor,
    );
