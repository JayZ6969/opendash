import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/active_theme.dart';
import '../../theme/colors.dart';
import '../../themes/engine/theme_api.dart' show SettingsStyle;

export '../../themes/engine/theme_api.dart' show SettingsStyle;

/// The active theme's [SettingsStyle] for the page under it: Settings,
/// Apps, Diagnostics and the pages opened from them. Anywhere else (a
/// dialog over the dash, the boot screen) the controls keep core's look.
class SettingsLook extends InheritedWidget {
  const SettingsLook({super.key, required this.style, required super.child});
  final SettingsStyle style;

  static SettingsStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsLook>()?.style ?? const SettingsStyle();

  @override
  bool updateShouldNotify(SettingsLook old) => !identical(old.style, style);
}

/// Wraps one of core's full-screen pages in the active theme's style.
class SettingsLookScope extends ConsumerWidget {
  const SettingsLookScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      SettingsLook(style: ref.watch(activeSkinProvider.select((t) => t.host.settings)), child: child);
}

extension SettingsStyleDraw on SettingsStyle {
  Color get accentColor => accent.of(DashColors.current);
  Color get headerColor => header.of(DashColors.current);

  String cased(String s) => upperCase ? s.toUpperCase() : s;

  /// A label in the theme's family; [core] where the theme keeps Archivo.
  TextStyle label(TextStyle core, double size, {double spacing = 1.5}) => fontFamily == null
      ? core
      : core.copyWith(fontFamily: fontFamily, fontVariations: const [], fontWeight: FontWeight.w600, fontSize: size, letterSpacing: spacing);
}

/// The mark beside a header or on the open section: a bar, leaning when the
/// style is [SettingsStyle.slanted].
class SettingsMark extends StatelessWidget {
  const SettingsMark({super.key, required this.color, required this.slanted, this.radius = 2});
  final Color color;
  final bool slanted;
  final double radius;

  @override
  Widget build(BuildContext context) => slanted
      ? CustomPaint(painter: _LeanPainter(color))
      : DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)));
}

class _LeanPainter extends CustomPainter {
  _LeanPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final lean = (size.height * 0.29).clamp(0.0, size.width * 0.45);
    canvas.drawPath(
      Path()
        ..moveTo(lean, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width - lean, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LeanPainter old) => old.color != color;
}
