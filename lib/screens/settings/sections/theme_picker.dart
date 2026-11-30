import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/active_theme.dart';
import '../../../state/settings_state.dart';
import '../../../state/theme_state.dart';
import '../../../state/theme_states.dart';
import '../../../state/theme_trial.dart';
import '../../../themes/apex/apex_theme.dart' show ApexTheme;
import '../../../themes/engine/theme_api.dart' show DashSkin;
import '../../../theme/colors.dart';
import '../../../theme/dash_theme.dart';
import '../../../theme/typography.dart';
import '../../../theme/tokens.dart';

/// The themes the rider may pick ([selectableThemesProvider]). The one kept
/// is selected; tapping another tries it on the dash for a few seconds
/// (`ThemeTrialNotifier`): nothing changes for good until the rider keeps it.
class ThemeList extends ConsumerWidget {
  const ThemeList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kept = ref.watch(storedThemeIdProvider);
    final palette = ref.watch(themeProvider);
    return Wrap(
      spacing: 14,
      runSpacing: 16,
      children: [
        for (final t in ref.watch(selectableThemesProvider))
          _Card(
            key: ValueKey('theme-family-${t.id}'),
            label: t.name,
            tag: t.id == kept ? null : 'Try it',
            credit: t.credits == null ? null : 'by ${t.credits!.author} · ${t.credits!.license}',
            selected: t.id == kept,
            ground: (t.id == kept ? palette : previewPaletteFor(t, palette)).ink,
            painter: previewFor(t, t.id == kept ? palette : previewPaletteFor(t, palette)),
            onTap: () {
              HapticFeedback.selectionClick();
              if (t.id == kept) return;
              if (ref.read(themeTrialProvider.notifier).start(t.id, source: 'picker')) {
                // The trial is on the dash: show it.
                ref.read(settingsScreenOpenProvider.notifier).close();
              }
            },
          ),
      ],
    );
  }
}

/// A small true picture of [theme] in [p].
/// What [theme] would look like on the dash right now: its day palette while
/// the dash shows a light one (auto theme by day, or a light palette the
/// rider picked), else its night palette.
DashTheme previewPaletteFor(DashSkin theme, DashTheme shown) =>
    (shown.isLight ? theme.defaultDay ?? theme.defaultNight : theme.defaultNight).palette;

CustomPainter previewFor(DashSkin theme, DashTheme p) => theme.id == 'apex' ? _ApexPreviewPainter(p) : _PreviewPainter(p);

/// The palettes of the kept theme, as cards with a miniature of it.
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
              painter: previewFor(ref.watch(activeSkinProvider), t),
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
    this.credit,
  });

  /// Who made it and under which licence, in full in Settings → Licences.
  final String? credit;

  final String label;
  final String? tag;
  final bool selected;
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
            AnimatedContainer(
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
                  style: DashText.caption(18, color: DashColors.bone),
                ),
              ),
            if (credit != null)
              SizedBox(
                width: 190,
                child: Text(credit!, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashText.caption(18, color: DashColors.ash)),
              ),
          ],
        ),
      );
}

/// Apex in miniature: the band, the big digits' block, the slanted badge.
class _ApexPreviewPainter extends CustomPainter {
  _ApexPreviewPainter(this.p);
  final DashTheme p;

  @override
  void paint(Canvas canvas, Size size) {
    final brand = ApexTheme.brandIn(p);
    for (var i = 0; i < 14; i++) {
      canvas.drawRect(Rect.fromLTWH(12 + i * 12, 14, 8, 10), Paint()..color = i < 9 ? (i < 6 ? p.bone : brand) : p.slate);
    }
    canvas.drawRect(Rect.fromLTWH(30, 36, 50, 46), Paint()..color = p.bone);
    canvas.drawRect(Rect.fromLTWH(12, 88, 96, 4), Paint()..color = brand);
    final badge = Path()
      ..moveTo(120, 36)
      ..lineTo(178, 36)
      ..lineTo(172, 54)
      ..lineTo(114, 54)
      ..close();
    canvas.drawPath(badge, Paint()..color = p.normal);
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(116 + i * 12, 64, 8, 8), Paint()..color = i < 4 ? p.bone : p.slate);
    }
  }

  @override
  bool shouldRepaint(_ApexPreviewPainter old) => old.p != p;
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
