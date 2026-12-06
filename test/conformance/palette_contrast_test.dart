import 'dart:math' as math;
import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/release_notes.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/theme/dash_theme.dart';
import 'package:opendash/themes/registry.dart';
import 'package:opendash/widgets/overlays/whats_new_card.dart';

import '../support/color_vision.dart';

/// WCAG contrast: 4.5 for text, 3 for a gauge arc, an icon or text of 24 px
/// and up. A palette that fails one of these is unreadable in sunlight
/// somewhere: until 2026-11-28 the Light theme drew its turn-signal amber
/// at 2.9 and the charging arc at 2.2.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Every palette of every registered theme.
final palettes = [
  for (final theme in themeRegistry)
    for (final p in theme.palettes) (id: '${theme.id}/${p.id}', palette: p.palette),
];

/// How far apart (CIE76, as seen) a mode accent must be from another mode
/// accent and from the fault red. Protanopia and deuteranopia are the common
/// deficiencies (about one man in twelve); tritanopia is rare and held only
/// against the fault red. A mode is also always a word on screen, so
/// accents among themselves are held lower than against the red.
const modesApart = {ColorVision.typical: 15.0, ColorVision.protanopia: 5.0, ColorVision.deuteranopia: 5.0};
const apartFromCritical = {
  ColorVision.typical: 10.0,
  ColorVision.protanopia: 10.0,
  ColorVision.deuteranopia: 10.0,
  ColorVision.tritanopia: 5.0,
};

/// Palettes that were on riders' screens before this test, below a floor.
/// Changing them changes what riders see, which is the owner's call
/// (research/progress/theme-engine.md, open questions). A new palette may not
/// add to this list, and a fixed one has to leave it.
const knownGaps = {
  'classic/ember deuteranopia SPORT~critical',
  'classic/carbon-gt tritanopia HYPER~critical',
  'classic/light deuteranopia NORMAL~HYPER',
};

void main() {
  // Light by day, the rider's dark theme at night (CLAUDE.md): a theme with
  // no light palette stays dark at noon in sunlight.
  test('every theme has a day palette and a night palette', () {
    for (final theme in themeRegistry) {
      expect(theme.defaultDay?.palette.isLight, isTrue, reason: theme.id);
      expect(theme.defaultNight.palette.isLight, isFalse, reason: theme.id);
      expect({for (final p in theme.palettes) p.palette.name}.length, theme.palettes.length,
          reason: '${theme.id}: palettes are stored by name, so each needs its own');
    }
  });

  test('mode accents are told apart, and from the fault red, also with colour-vision deficiencies', () {
    final gaps = <String>{};
    for (final (:id, :palette) in palettes) {
      final modes = {
        'ECO': palette.eco,
        'NORMAL': palette.normal,
        'SPORT': palette.sport,
        'HYPER': palette.hyper,
        'DIY': palette.diy,
      };
      final names = modes.keys.toList();
      for (final v in ColorVision.values) {
        final floor = modesApart[v];
        if (floor != null) {
          for (var i = 0; i < names.length; i++) {
            for (var j = i + 1; j < names.length; j++) {
              if (v.deltaE(modes[names[i]]!, modes[names[j]]!) < floor) gaps.add('$id ${v.name} ${names[i]}~${names[j]}');
            }
          }
        }
        for (final e in modes.entries) {
          if (v.deltaE(e.value, palette.critical) < apartFromCritical[v]!) gaps.add('$id ${v.name} ${e.key}~critical');
        }
      }
    }
    expect(gaps, knownGaps);
  });

  test('warning and fault colours are never a mode accent', () {
    for (final (:id, :palette) in palettes) {
      for (final mode in DashTheme.accentModes) {
        final c = palette.accentNamed(mode);
        expect(c, isNot(palette.critical), reason: '$id $mode');
        if (mode != 'CHARGING' && mode != 'PARKED') expect(c, isNot(palette.warning), reason: '$id $mode');
      }
    }
  });

  for (final (:id, palette: t) in palettes) {
    test('$id is readable', () {
      void atLeast(String what, Color fg, Color bg, double min) =>
          expect(contrast(fg, bg), greaterThanOrEqualTo(min), reason: '$id: $what');

      atLeast('text on the ground', t.bone, t.ink, 7);
      atLeast('text on a card', t.bone, t.inkLift, 7);
      for (final ground in [t.ink, t.inkLift]) {
        atLeast('captions', t.ash, ground, 4.5);
        atLeast('fault red, also as text', t.critical, ground, 4.5);
        atLeast('warning amber, also as text', t.warning, ground, 4.5);
      }
      for (final mode in DashTheme.accentModes) {
        atLeast('$mode accent', t.accentNamed(mode), t.ink, 3);
      }
      // DIY is tuned per palette as the stock modes are: on the ground and
      // on a card it reads at least as well as the palette's weakest stock
      // mode does there, up to the text floor.
      for (final ground in [t.ink, t.inkLift]) {
        final weakest = [for (final m in DriveMode.values) contrast(t.accentFor(m), ground)].reduce(math.min);
        atLeast('DIY accent as the stock modes', t.diy, ground, math.min(weakest, 4.5));
      }
      // The mode ladder's idle rows are ash at 80%, 24 px and up.
      atLeast('idle mode names', Color.lerp(t.ink, t.ash, 0.8)!, t.ink, 3);
    });
  }

  // What's new tags its lines NEW, IMPROVED and FIXED on a fill of their
  // colour, and its keys and the trial's timer wear the mode accent: in
  // every palette and every mode, the word reads on its fill as a caption
  // does and the accent stands off the card as a gauge does.
  test("what's new tags, its keys and the trial's timer read in every mode", () {
    for (final (:id, palette: t) in palettes) {
      for (final mode in [...DriveMode.values.map((m) => m.name), 'custom']) {
        final accent = mode == 'custom' ? t.diy : t.accentFor(DriveMode.values.byName(mode));
        final fills = {for (final k in NoteKind.values) k: noteKindColour(t, k, accent)};
        final kinds = fills.keys.toList();
        for (var i = 0; i < kinds.length; i++) {
          for (var j = i + 1; j < kinds.length; j++) {
            expect(ColorVision.typical.deltaE(fills[kinds[i]]!, fills[kinds[j]]!), greaterThanOrEqualTo(10),
                reason: '$id $mode: ${kinds[i].word} and ${kinds[j].word} told apart');
          }
        }
        for (final MapEntry(key: k, value: fill) in fills.entries) {
          expect(contrast(textOn(t, fill), fill), greaterThanOrEqualTo(4.5), reason: '$id $mode ${k.word}');
        }
        expect(contrast(textOn(t, accent), accent), greaterThanOrEqualTo(4.5), reason: '$id $mode: a key filled with the accent');
        expect(contrast(accent, t.inkLift), greaterThanOrEqualTo(3), reason: '$id $mode: the accent on a card');
      }
    }
  });

  // DIY shares the dial with everything else the dash colours: the charge
  // arc, the parked grey, the reverse amber and the fault red, as a rider
  // with each colour vision sees them.
  test('the DIY accent is told apart from every other colour the dash wears', () {
    final gaps = <String>{};
    for (final (:id, palette: t) in palettes) {
      final others = {'CHARGING': t.charging, 'PARKED': t.parked, 'warning': t.warning, 'critical': t.critical};
      for (final v in ColorVision.values) {
        for (final e in others.entries) {
          final floor = (e.key == 'warning' || e.key == 'critical') ? apartFromCritical[v] : modesApart[v];
          if (floor != null && v.deltaE(t.diy, e.value) < floor) gaps.add('$id ${v.name} DIY~${e.key}');
        }
      }
    }
    expect(gaps, isEmpty);
  });

  test('a palette sets its own DIY accent, and one that does not gets one for its ground', () {
    for (final (:id, palette: t) in palettes) {
      expect(t.diyColor, isNotNull, reason: '$id: a shipped palette tunes its DIY accent');
    }
    const bare = DashTheme(
      name: 'Bare',
      ink: Color(0xFF000000),
      inkLift: Color(0xFF111111),
      bone: Color(0xFFFFFFFF),
      ash: Color(0xFF999999),
      slate: Color(0xFF333333),
      eco: Color(0xFF39D353),
      normal: Color(0xFF5AA9FF),
      sport: Color(0xFFFF6600),
      hyper: Color(0xFFFF2EC4),
      charging: Color(0xFF33C3F5),
      parked: Color(0xFF8A8A8A),
      critical: Color(0xFFFF3B30),
      warning: Color(0xFFFFC53D),
    );
    final day = bare.copyWith(ink: const Color(0xFFF2F2F2), inkLift: const Color(0xFFFFFFFF), bone: const Color(0xFF0D0D0D));
    expect(bare.diy, DashTheme.diyNight);
    expect(day.diy, DashTheme.diyDay);
    expect(contrast(day.diy, day.ink), greaterThanOrEqualTo(4.5));
    expect(contrast(bare.diy, bare.ink), greaterThanOrEqualTo(4.5));
    expect(bare.withAccent('DIY', const Color(0xFF123456)).diy, const Color(0xFF123456));
    expect(bare.accentNamed('DIY'), bare.diy);
  });

  test('no mode accent can be taken for the fault red', () {
    for (final (:id, palette: t) in palettes) {
      for (final mode in DashTheme.accentModes) {
        final a = HSLColor.fromColor(t.accentNamed(mode)), c = HSLColor.fromColor(t.critical);
        final hue = (a.hue - c.hue).abs();
        final apart = math.min(hue, 360 - hue);
        // Grey has no hue to confuse.
        if (a.saturation < 0.25) continue;
        expect(apart, greaterThanOrEqualTo(12), reason: '$id: $mode against critical');
      }
    }
  });
}
