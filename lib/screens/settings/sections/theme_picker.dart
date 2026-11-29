import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/theme_state.dart';
import '../../../state/toast_state.dart';
import '../../../theme/colors.dart';
import '../../../theme/dash_theme.dart';
import '../../../theme/typography.dart';
import '../../../theme/tokens.dart';

/// The looks OpenDash offers. Classic is the only one yet; the next is
/// named so riders know more are coming, and taps on it only say so.
class ThemeList extends ConsumerWidget {
  const ThemeList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(themeProvider);
    return Wrap(
      spacing: 14,
      runSpacing: 16,
      children: [
        _Card(
          key: const ValueKey('theme-family-classic'),
          label: 'Classic',
          selected: true,
          ground: palette.ink,
          painter: _PreviewPainter(palette),
          onTap: () => HapticFeedback.selectionClick(),
        ),
        _Card(
          key: const ValueKey('theme-family-apex'),
          label: 'Apex',
          tag: 'Coming soon',
          selected: false,
          dimmed: true,
          ground: const Color(0xFF0A0A0A),
          painter: _ApexPreviewPainter(),
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(toastProvider.notifier).show('Apex is coming in a later update');
          },
        ),
      ],
    );
  }
}

/// The styles of the Classic theme, as cards with a miniature of the dial.
/// [styles] are the ones offered here; [selected] is the one this row
/// stands for; [onScreen] marks the one the dash is wearing now.
class StyleCards extends ConsumerWidget {
  const StyleCards({super.key, required this.styles, required this.selected, required this.onPick, this.onScreen});

  final List<DashTheme> styles;
  final String selected;
  final ValueChanged<DashTheme> onPick;
  final String? onScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
        spacing: 14,
        runSpacing: 16,
        children: [
          for (final t in styles)
            _Card(
              key: ValueKey('theme-${t.name.toLowerCase()}'),
              label: t.name,
              tag: onScreen == t.name ? 'On screen' : null,
              selected: selected == t.name,
              ground: t.ink,
              painter: _PreviewPainter(t),
              onTap: () {
                HapticFeedback.lightImpact();
                onPick(t);
              },
            ),
        ],
      );
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.label,
    required this.selected,
    required this.ground,
    required this.painter,
    required this.onTap,
    this.tag,
    this.dimmed = false,
  });

  final String label;
  final String? tag;
  final bool selected;
  final bool dimmed;
  final Color ground;
  final CustomPainter painter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: dimmed ? 0.55 : 1,
              child: AnimatedContainer(
                duration: DashMotion.fast,
                width: 190,
                height: 114,
                decoration: BoxDecoration(
                  color: ground,
                  borderRadius: BorderRadius.circular(DashRadius.card),
                  border: Border.all(
                    color: selected ? DashColors.bone : DashColors.slate,
                    width: selected ? 2 : 1.5,
                  ),
                ),
                child: CustomPaint(painter: painter),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 190,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.caption(18, color: selected ? DashColors.bone : DashColors.ash),
              ),
            ),
            // Under the name, not on the card: there it hid the preview it
            // was about.
            if (tag != null)
              SizedBox(
                width: 190,
                child: Text(
                  tag!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption(18, color: dimmed ? DashColors.warning : DashColors.bone),
                ),
              ),
          ],
        ),
      );
}

/// A hint of the coming theme: orange segments on black.
class _ApexPreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const lit = Color(0xFFFF6600), unlit = Color(0xFF1F1F1F);
    for (var i = 0; i < 12; i++) {
      final r = Rect.fromLTWH(14 + i * 13.5, 18, 10, 16);
      canvas.drawRect(r, Paint()..color = i < 8 ? lit : unlit);
    }
    for (var i = 0; i < 8; i++) {
      final r = Rect.fromLTWH(14 + i * 13.5, size.height - 30, 10, 12);
      canvas.drawRect(r, Paint()..color = i < 6 ? lit : unlit);
    }
  }

  @override
  bool shouldRepaint(_ApexPreviewPainter old) => false;
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.t);
  final DashTheme t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.62);
    final rect = Rect.fromCircle(center: c, radius: size.height * 0.42);
    canvas.drawArc(rect, math.pi * 0.83, math.pi * 1.34, false, Paint()..color = t.slate..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawArc(rect, math.pi * 0.83, math.pi * 0.8, false, Paint()..color = t.bone..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round);
    final dots = [t.eco, t.normal, t.sport, t.hyper];
    for (var i = 0; i < dots.length; i++) {
      canvas.drawCircle(Offset(size.width * 0.5 + (i - 1.5) * 18, size.height * 0.84), 4, Paint()..color = dots[i]);
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.t != t;
}

/// Six mode circles; tapping one reveals the preset grid beneath.
class AccentPicker extends ConsumerStatefulWidget {
  const AccentPicker({super.key});

  @override
  ConsumerState<AccentPicker> createState() => _AccentPickerState();
}

class _AccentPickerState extends ConsumerState<AccentPicker> {
  String? _editing;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final mode in DashTheme.accentModes) ...[
              GestureDetector(
                key: ValueKey('accent-$mode'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _editing = _editing == mode ? null : mode);
                },
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: DashMotion.fast,
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.accentNamed(mode),
                        border: Border.all(color: _editing == mode ? DashColors.bone : Colors.transparent, width: 2),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(mode, style: DashText.mode(DashColors.ash, size: 18)),
                  ],
                ),
              ),
              const SizedBox(width: 22),
            ],
          ],
        ),
        AnimatedSize(
          duration: DashMotion.fast,
          curve: DashMotion.valueCurve,
          alignment: Alignment.topLeft,
          child: _editing == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Container(
                    key: const ValueKey('accent-popover'),
                    padding: const EdgeInsets.all(DashSpace.cardPad),
                    decoration: BoxDecoration(
                      color: DashColors.inkLift,
                      borderRadius: BorderRadius.circular(DashRadius.card),
                      border: Border.all(color: DashColors.slate, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$_editing accent', style: DashText.caption(18)),
                        const SizedBox(height: 12),
                        for (var row = 0; row < 2; row++)
                          Padding(
                            padding: EdgeInsets.only(bottom: row == 0 ? 12 : 0),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = row * 4; i < row * 4 + 4; i++) ...[
                                  GestureDetector(
                                    key: ValueKey('preset-$i'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      ref.read(themeProvider.notifier).setAccent(_editing!, accentPresets[i]);
                                    },
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accentPresets[i],
                                        border: Border.all(
                                          color: theme.accentNamed(_editing!) == accentPresets[i] ? DashColors.bone : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (i % 4 != 3) const SizedBox(width: 16),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
