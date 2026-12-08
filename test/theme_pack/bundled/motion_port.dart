// The Motion layout as pack elements, in MotionLayout's coordinates: one
// layout for the five, each naming its art.
import 'package:opendash/themes/engine/theme_api.dart' show DashSkin;

import 'ports.dart';

/// MotionLayout.
const _l = 40.0, _w = 1200.0;
const _figTop = 568.0, _figH = 80.0, _rowTop = 656.0, _rowH = 96.0;
const _sideL = 96.0, _sideR = 904.0, _sideW = 280.0;

/// A space in Archivo at weight 500.
double _space(num size) => size * 0.2049;

Map<String, Object?> _card(List<num> rect, {Object? when}) => shape('rrect', rect, fill: 'inkLift', stroke: 'slate', strokeWidth: 1, radius: 20, when: when);

Map<String, Object?> motionPack(DashSkin t, String art) {
  const nav = 'navActive', idle = 'navIdle';
  // A figure: its caption (20) over its value (30), 8 apart, in the middle
  // of the row.
  const cap = (_figH - 58) / 2, val = cap + 28;
  // A big figure (64) over its caption (20), 10 apart, in the middle of 112.
  const side = 300 + (112 - 94) / 2;
  Map<String, Object?> unit({String? bind, String? text, String color = 'bone'}) => sfx(bind: bind, text: text, size: 30, color: color, gap: _space(30));
  Map<String, Object?> caption(String text, num x, num w, {Object? when}) => label(text, r(x, _figTop + cap, w, 20), size: 20, spacing: 4, align: 'center', when: when);

  /// The row's cells from the left: the trip, the odometer, the power, the
  /// temperature (one figure), or all four in a cell as wide as four.
  List<Object?> figures(bool all) {
    final when = [idle, all ? 'tempsAll' : 'tempsOne'];
    final u = _w / (all ? 29 : 17);
    final x1 = _l + 5 * u, x2 = _l + 9 * u, x3 = _l + 13 * u, tw = _l + _w - x3;
    return [
      control('trip', r(_l, _figTop, 5 * u, _figH), when: when, style: {
        'flow': 'center'
      }, figure: [
        readout('trip.word', r(0, 0, 5 * u, 20), size: 20, color: 'ash', spacing: 4, align: 'center'),
        readout('trip.value', r(0, 28, 5 * u, 30), size: 30, align: 'center', suffix: unit(bind: 'trip.unit')),
      ], reset: [
        glyph('reset', r(0, 0, 26, 26), color: 'ash'),
      ]),
      caption('ODO', x1, 4 * u, when: when),
      readout('ride.odo', r(x1, _figTop + val, 4 * u, 30), size: 30, align: 'center', when: when, suffix: unit(bind: 'ride.unit')),
      readout('power.word', r(x2, _figTop + cap, 4 * u, 20), size: 20, color: 'ash', spacing: 4, align: 'center', when: when),
      readout('power.magnitude', r(x2, _figTop + val, 4 * u, 30), size: 30, align: 'center', when: when, suffix: unit(text: 'kW')),
      if (!all)
        control('temps', r(x3, _figTop, tw, _figH), when: when, child: [
          readout('temps.label', r(0, cap, tw, 20), size: 20, color: 'ash', spacing: 4, align: 'center'),
          readout('temps.text', r(0, val, tw, 30), size: 30, align: 'center', suffix: unit(bind: 'temps.unit')),
        ])
      else
        control('temps', r(x3, _figTop, tw, _figH), when: when, child: [
          shape('rrect', r(0, 0, tw, _figH), stroke: 'slate', strokeWidth: 1, radius: 20),
          for (final (i, (name, bind)) in const [('MOTOR', 'temps.motor'), ('MCU', 'temps.controller'), ('BMS', 'temps.bms'), ('PACK', 'temps.pack')].indexed) ...[
            label(name, r(i * tw / 4, cap, tw / 4, 20), size: 20, spacing: 4, align: 'center'),
            readout(bind, r(i * tw / 4, val, tw / 4, 30), size: 30, align: 'center', suffix: unit(bind: 'temps.unit')),
          ],
        ]),
    ];
  }

  // Now playing, then the rider's shortcut, APPS, SETTINGS and the trunk;
  // with no shortcut chosen the media card takes its room.
  const shortcutW = 240.0, appsW = 150.0, settingsW = 176.0, trunkW = 112.0, gap = 10.0;
  const rest = appsW + settingsW + trunkW + 3 * gap;
  const keys = {'fill': 'inkLift', 'foreground': 'bone', 'radius': 20, 'fontFamily': 'Archivo', 'labelSize': 22, 'border': 'slate'};
  // The media card's column: title 24, 6, artist 20, 8, the line 4.
  const col = (_rowH - 62) / 2;
  List<Object?> media(double mediaW, String when) {
    final textW = mediaW - 20 - 8 - 256 - 12;
    return [
      _card(r(_l, _rowTop, mediaW, _rowH), when: when),
      control('volumeKey', r(_l + 20, _rowTop, textW, _rowH), when: when, child: [
        readout('media.title', r(0, col, textW, 24), size: 24),
        readout('media.subtitle', r(0, col + 30, textW, 20), size: 20, weight: 400, color: 'ash'),
        // No track: the theme's line is as long as the track has played.
        gauge('bar', 'media.progress', r(0, col + 58, textW, 4), fill: 'accent', thickness: 4),
      ]),
      control('mediaTransport', r(_l + mediaW - 8 - 256, _rowTop + (_rowH - 80) / 2, 256, 80), when: when, style: {
        'fill': 'slate',
        'foreground': 'bone',
        'radius': 40,
        'primary': {'fill': 'accent', 'foreground': 'ink', 'radius': 40},
      }),
    ];
  }

  return packFrom(
    t,
    blurb: 'The mode and the speed in the middle, its art moving behind',
    dash: {
      'elements': [
        {'kind': 'art', 'name': art, 'rect': r(0, 0, 1280, 768), 'fields': 'art'},
        // The mode's word in its colour over a hairline of it: 28, 10, 3.
        control('modeBadge', r(540, 196, 200, 80), child: [
          readout('mode.label', r(0, 19.5, 200, 28), size: 28, weight: 600, spacing: 6, color: 'mode', align: 'center'),
          shape('rect', r(76, 57.5, 48, 3), fill: 'mode'),
        ]),
        readout('hero.text', r(440, 284, 400, 168), size: 168, weight: 300, spacing: -4, align: 'center'),
        // The unit, or what the scooter is doing (READY, CRUISE, REVERSE).
        readout('hero.caption', r(440, 452, 400, 32), size: 22, spacing: 4, color: 'ash', align: 'center', upperCase: true),
        readout('battery.value', r(_sideL, side, _sideW, 64), size: 64, weight: 300, suffix: sfx(text: '%', size: 26, weight: 500, gap: _space(26), keep: true)),
        label('BATTERY', r(_sideL, side + 74, _sideW, 20), size: 20, spacing: 4),
        readout('range.value', r(_sideR, side, _sideW, 64), size: 64, weight: 300, align: 'right', suffix: sfx(bind: 'range.unit', size: 26, weight: 500, gap: _space(26), keep: true)),
        readout('range.word', r(_sideR, side + 74, _sideW, 20), size: 20, spacing: 4, color: 'ash', align: 'right'),
        ...figures(false),
        ...figures(true),
        // The turn, in the figures' place while navigation runs.
        _card(r(_l, _figTop, _w, _figH), when: nav),
        control('turnArrow', r(_l + 20, _figTop + (_figH - 48) / 2, 48, 48), style: {'foreground': 'accent', 'fill': 'inkLift'}, when: nav),
        readout('nav.distance', r(_l + 84, _figTop, 150, _figH), size: 40, shrink: true, when: nav),
        readout('nav.instruction', r(_l + 246, _figTop, 706, _figH), size: 24, lines: 2, when: nav),
        readout('nav.totals', r(_l + 964, _figTop, 156, _figH), size: 22, color: 'ash', align: 'right', shrink: true, when: nav),
        control('navClose', r(_l + _w - 80, _figTop, 80, _figH), when: nav),
        ...media(_w - rest - shortcutW - gap, 'shortcutSet'),
        ...media(_w - rest, 'shortcutNone'),
        control('shortcutKey', r(_l + _w - rest - shortcutW, _rowTop, shortcutW, _rowH), when: 'shortcutSet', style: keys),
        control('appsKey', r(_l + _w - rest + gap, _rowTop, appsW, _rowH), style: keys),
        control('settingsKey', r(_l + _w - trunkW - gap - settingsW, _rowTop, settingsW, _rowH), style: keys),
        control('trunkKey', r(_l + _w - trunkW, _rowTop, trunkW, _rowH), style: keys),
        control('modePicker', r(440, 184, 400, 368), style: {'radius': 20, 'fontFamily': 'Archivo'}),
      ],
    },
  );
}
