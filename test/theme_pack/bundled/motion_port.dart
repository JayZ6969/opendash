// The Motion layout (lib/themes/motion/motion_theme.dart) as pack elements,
// in MotionLayout's coordinates. One layout for the five; each names its art.
import 'package:flutter/painting.dart';
import 'package:opendash/themes/motion/motion_theme.dart';

import 'ports.dart';

const _l = MotionLayout.left, _w = MotionLayout.width;

/// The figures' cells: flex 5, 4, 4, 4 across the row.
double _cellW(int i) => (i == 0 ? 5 : 4) * _w / 17;
double _cellX(int i) => _l + [for (var k = 0; k < i; k++) _cellW(k)].fold(0.0, (a, b) => a + b);

Map<String, Object?> motionPack(MotionTheme t) {
  const figTop = MotionLayout.figuresTop, figH = MotionLayout.figuresHeight;
  // A figure: its caption over its value, centred as a column of 20 + 8 + 30.
  const capTop = figTop + (figH - 58) / 2, valTop = capTop + 28;
  // Four px short of MotionLayout's 96: the keys stop where core's handle
  // into Apps starts (y 748).
  const rowTop = MotionLayout.rowTop, rowH = MotionLayout.rowHeight - 4;
  // The bottom row with the shortcut key (Lock until the rider chooses).
  const shortcutW = 240.0, appsW = 150.0, settingsW = 176.0, trunkW = 112.0, gap = 10.0;
  const mediaW = _w - shortcutW - appsW - settingsW - trunkW - 4 * gap;
  const keys = {'fill': 'inkLift', 'foreground': 'bone', 'radius': 20, 'fontFamily': 'Archivo', 'labelSize': 22, 'border': 'slate'};
  // The media card's column: title 24, 6, subtitle 20, 8, the line 4.
  const mediaTextW = mediaW - 20 - 8 - 256 - 12, colTop = (rowH - 62) / 2;
  // A must-have stays out of the banner's reach (to y 216): the badge comes
  // down 20 px from MotionLayout's and the speed gives it 12 px of its top.
  final b = MotionLayout.badge.translate(0, 20), h = Rect.fromLTRB(MotionLayout.hero.left, 296, MotionLayout.hero.right, MotionLayout.hero.bottom);
  const side = MotionLayout.sideTop + (MotionLayout.sideHeight - 94) / 2;
  const nav = 'navActive', idle = 'navIdle';
  return packFrom(
    t,
    blurb: 'The mode and the speed in the middle, its art moving behind',
    dash: {
      'elements': [
        {'kind': 'art', 'name': t.art, 'rect': r(0, 0, 1280, 768)},
        control('modeBadge', r(b.left, b.top, b.width, b.height), child: [
          readout('mode.label', r(0, (b.height - 41) / 2, b.width, 28), size: 28, weight: 600, spacing: 5.5, color: 'mode', align: 'center'),
          shape('rect', r((b.width - 48) / 2, (b.height - 41) / 2 + 38, 48, 3), fill: 'mode'),
        ]),
        readout('hero.text', r(h.left, h.top, h.width, h.height), size: h.height, weight: 300, spacing: -4, align: 'center'),
        // Motion's line under the speed is the state word when there is one
        // (READY, CRUISE); a pack always shows the unit (a must-have).
        readout('hero.unit', r(h.left, MotionLayout.unitTop, h.width, 32), size: 22, spacing: 4, color: 'ash', align: 'center', upperCase: true),
        // The battery on the left, the range on the right: the figure over its caption.
        readout('battery.soc', r(MotionLayout.sideLeft, side, MotionLayout.sideWidth, 64), size: 64, weight: 300),
        label('BATTERY', r(MotionLayout.sideLeft, side + 74, MotionLayout.sideWidth, 20), size: 20, spacing: 4),
        readout('range.value', r(MotionLayout.sideRight, side, MotionLayout.sideWidth - 52, 64), size: 64, weight: 300, align: 'right'),
        readout('range.unit', r(MotionLayout.sideRight + MotionLayout.sideWidth - 48, side + 30, 48, 26), size: 26, color: 'ash'),
        readout('range.word', r(MotionLayout.sideRight, side + 74, MotionLayout.sideWidth, 20), size: 20, spacing: 4, color: 'ash', align: 'right'),
        // The figures, while no route runs.
        control('trip', r(_cellX(0), figTop, _cellW(0), figH), when: idle, figure: [
          label('TRIP', r(0, capTop - figTop - 2, _cellW(0), 24), size: 20, spacing: 4, align: 'center'),
          readout('trip.value', r(0, valTop - figTop - 2, _cellW(0) / 2 + 6, 36), size: 30, align: 'right'),
          readout('trip.unit', r(_cellW(0) / 2 + 12, valTop - figTop - 2, 60, 36), size: 30),
        ]),
        label('ODO', r(_cellX(1), capTop, _cellW(1), 20), size: 20, spacing: 4, align: 'center', when: idle),
        readout('ride.odo', r(_cellX(1), valTop, _cellW(1) / 2 + 30, 30), size: 30, align: 'right', when: idle),
        readout('ride.unit', r(_cellX(1) + _cellW(1) / 2 + 36, valTop, 60, 30), size: 30, when: idle),
        label('POWER', r(_cellX(2), capTop, _cellW(2), 20), size: 20, spacing: 4, align: 'center', when: idle),
        readout('power.kw', r(_cellX(2), valTop, _cellW(2) / 2 + 10, 30), size: 30, align: 'right', when: idle),
        label('kW', r(_cellX(2) + _cellW(2) / 2 + 18, valTop, 50, 30), size: 30, color: 'bone', when: idle),
        control('temps', r(_cellX(3), figTop, _cellW(3), figH), when: idle, child: [
          label('MOTOR', r(0, capTop - figTop, _cellW(3), 20), size: 20, spacing: 4, align: 'center'),
          readout('temps.text', r(0, valTop - figTop, _cellW(3) / 2 + 8, 30), size: 30, align: 'right'),
          readout('temps.unit', r(_cellW(3) / 2 + 14, valTop - figTop, 60, 30), size: 30),
        ]),
        // The turn, in the figures' place while navigation runs.
        shape('rrect', r(_l, figTop, _w, figH), fill: 'inkLift', stroke: 'slate', strokeWidth: 1, radius: 20, when: nav),
        control('turnArrow', r(_l + 20, figTop + (figH - 48) / 2, 48, 48), style: {'foreground': 'accent'}, when: nav),
        readout('nav.distance', r(_l + 84, figTop, 150, figH), size: 40, lineHeight: null, when: nav),
        readout('nav.instruction', r(_l + 246, figTop, 640, figH), size: 24, lineHeight: null, when: nav),
        readout('nav.total', r(_l + 898, figTop, 210, figH), size: 22, color: 'ash', align: 'right', lineHeight: null, when: nav),
        control('navClose', r(_l + _w - 80, figTop, 80, figH), when: nav),
        // Now playing, then the rider's shortcut, APPS, SETTINGS and the trunk.
        shape('rrect', r(_l, rowTop, mediaW, rowH), fill: 'inkLift', stroke: 'slate', strokeWidth: 1, radius: 20),
        control('volumeKey', r(_l + 20, rowTop, mediaTextW, rowH), child: [
          readout('media.title', r(0, colTop, mediaTextW, 24), size: 24),
          readout('media.subtitle', r(0, colTop + 30, mediaTextW, 20), size: 20, weight: 400, color: 'ash'),
          gauge('bar', 'media.progress', r(0, colTop + 58, mediaTextW, 4), track: 'slate', fill: 'accent', thickness: 4),
        ]),
        control('mediaTransport', r(_l + mediaW - 8 - 256, rowTop + (rowH - 80) / 2, 256, 80), style: {
          'fill': 'slate',
          'foreground': 'bone',
          'radius': 40,
          'primary': {'fill': 'accent', 'foreground': 'ink', 'radius': 40},
        }),
        control('shortcutKey', r(_l + mediaW + gap, rowTop, shortcutW, rowH), style: keys),
        control('appsKey', r(_l + mediaW + shortcutW + 2 * gap, rowTop, appsW, rowH), style: keys),
        control('settingsKey', r(_l + mediaW + shortcutW + appsW + 3 * gap, rowTop, settingsW, rowH), style: keys),
        control('trunkKey', r(_l + _w - trunkW, rowTop, trunkW, rowH), style: keys),
        control('modePicker', r(440, 184, 400, 432), style: {'radius': 20, 'fontFamily': 'Archivo'}),
      ],
    },
  );
}
