// Apex (lib/themes/apex/) as pack elements, in ApexLayout's coordinates.
// What the format cannot say is written down in the phase 5 ledger; where
// a rule of the check moved something, the line says so.
import 'package:opendash/themes/apex/apex_theme.dart';

import 'ports.dart';

const _f = 'Barlow Condensed';
const _l = ApexLayout.left, _rx = ApexLayout.right, _rw = ApexLayout.rightWidth;

/// A must-have stays out of the banner's reach (to y 216): the speed and
/// the badge start there, not at ApexLayout.heroTop (188).
const _top = 216.0;

Map<String, Object?> _cell(List<num> rect, {String? when}) => shape('rrect', rect, fill: 'inkLift', radius: 4, when: when);
Map<String, Object?> _edge(List<num> rect, {String color = 'slate', String? when}) => shape('rect', [rect[0], rect[1], 4, rect[3]], fill: color, when: when);

List<Object?> _band(String bind, {required String fill, List<(num, String)> zones = const []}) => [
      gauge('segments', bind, r(_l, ApexLayout.bandTop, 1194, 40), count: 30, gap: 6, lean: 0.29, thickness: 40, track: 'slate', fill: fill, zones: zones),
    ];

/// Media, then the shortcut, APPS, SETTINGS and the trunk (ApexBottomRow).
List<Object?> _bottomRow() {
  const top = ApexLayout.rowTop, h = ApexLayout.rowHeight, gap = 10.0;
  const shortcutW = 200.0, appsW = 150.0, settingsW = 170.0, trunkW = 120.0;
  const width = ApexLayout.right + ApexLayout.rightWidth - ApexLayout.left;
  const mediaW = width - shortcutW - appsW - settingsW - trunkW - 4 * gap;
  const textW = mediaW - 18 - 8 - 256 - 12, col = (h - 66) / 2;
  const key = {'fill': 'inkLift', 'foreground': 'bone', 'radius': 4, 'fontFamily': _f, 'labelSize': 26, 'onGround': true};
  return [
    _cell(r(_l, top, mediaW, h)),
    _edge(r(_l, top, mediaW, h)),
    control('volumeKey', r(_l + 18, top, textW, h), child: [
      readout('media.title', r(0, col, textW, 28), size: 28, family: _f, weight: 600),
      readout('media.subtitle', r(0, col + 32, textW, 22), size: 22, family: _f, weight: 400, color: 'ash'),
      gauge('bar', 'media.progress', r(0, col + 62, textW, 4), track: 'slate', fill: 'brand', thickness: 4),
    ]),
    control('mediaTransport', r(_l + mediaW - 8 - 256, top + (h - 80) / 2, 256, 80), style: {
      'fill': 'slate',
      'foreground': 'bone',
      'radius': 4,
      'primary': {'fill': 'brand', 'foreground': 'ink', 'radius': 4},
    }),
    control('shortcutKey', r(_l + mediaW + gap, top, shortcutW, h),
        style: {...key, 'foreground': 'brand', 'border': 'brand'}),
    control('appsKey', r(_l + mediaW + shortcutW + 2 * gap, top, appsW, h), style: key),
    control('settingsKey', r(_l + mediaW + shortcutW + appsW + 3 * gap, top, settingsW, h), style: key),
    control('trunkKey', r(_l + width - trunkW, top, trunkW, h), style: key),
  ];
}

/// A label over a value (ApexReadout), the value [size] tall.
List<Object?> _figure(String caption, String bind, num x, num y, num w, {num size = 40, String? unitBind, String color = 'bone', String? when}) => [
      label(caption, r(x, y, w, 20), size: 20, family: _f, weight: 600, spacing: 2, when: when),
      readout(bind, r(x, y + 26, unitBind == null ? w : w - 44, size), size: size, family: _f, weight: 600, color: color, when: when),
      if (unitBind != null) readout(unitBind, r(x + w - 40, y + 26 + size - 22, 40, 20), size: 20, family: _f, weight: 600, color: 'ash', when: when),
    ];

Map<String, Object?> apexPack(ApexTheme t) {
  const card = ApexLayout.cardTop, cardH = ApexLayout.cardHeight, cardW = ApexLayout.leftWidth;
  const idle = 'navIdle', nav = 'navActive';
  const valTop = card + (cardH - 66) / 2;
  const panel = ApexLayout.panelTop, pagesH = ApexLayout.pagesHeight;
  const pageW = _rw, inner = pageW - 24 - 16;
  return packFrom(
    t,
    blurb: 'An orange-on-black race face',
    // Apex keeps What's new's way back left of its speed, which reads one
    // glyph at a stop; a pack's speed takes its whole rect, so it goes
    // between the band and the badge.
    hostChanges: const {'noticeAt': [652, 150]},
    note: 'After Apex by Hrishikesh (Samarth Technologies).',
    thirdParty: const [
      {'what': 'Apex, the look', 'author': 'Hrishikesh (Samarth Technologies)', 'license': 'MIT'},
      {'what': 'Barlow Condensed', 'author': 'The Barlow Project Authors', 'license': 'OFL-1.1'},
    ],
    dash: {
      'elements': [
        // The power band: white, then Apex's orange from 18 of 30. Its top
        // four are the fault red on Apex; a pack never names that colour.
        ..._band('power.fraction', fill: 'bone', zones: [(0.6, 'brand')]),
        label('PWR', r(_l, ApexLayout.bandTop + 48, 120, 28), size: 26, family: _f, weight: 600, spacing: 2),
        readout('power.limitedWord', r(_l + 130, ApexLayout.bandTop + 48, 140, 28), size: 26, family: _f, weight: 600, spacing: 2, color: 'ash'),
        readout('power.kw', r(_l + 1194 - 160, ApexLayout.bandTop + 48, 110, 28), size: 28, family: _f, weight: 600, spacing: 1, align: 'right'),
        label('KW', r(_l + 1194 - 44, ApexLayout.bandTop + 48, 44, 28), size: 28, family: _f, weight: 600, spacing: 1, color: 'bone'),
        readout('hero.text', r(20, _top, 620, ApexLayout.heroTop + ApexLayout.heroHeight - _top), size: ApexLayout.heroTop + ApexLayout.heroHeight - _top, family: _f, weight: 600, spacing: -4, align: 'right'),
        readout('hero.unit', r(652, ApexLayout.heroTop + 190, 160, 36), size: 36, family: _f, weight: 600, spacing: 3, color: 'ash'),
        readout('hero.word', r(652, ApexLayout.heroTop + 234, 166, 30), size: 24, family: _f, weight: 600, spacing: 2, color: 'accent'),
        // Apex shows the battery on its panel's first page, and beside the
        // trip off it; a pack shows it outside its pages (a must-have).
        readout('battery.soc', r(652, ApexLayout.heroTop + 270, 160, 30), size: 28, family: _f, weight: 600),
        slant(r(_l, ApexLayout.slashTop, cardW, 14), fill: 'brand'),
        // The trip and the odometer, while no route runs.
        _cell(r(_l, card, cardW, cardH), when: idle),
        _edge(r(_l, card, cardW, cardH), when: idle),
        control('trip', r(_l + 20, card, 340, cardH), when: idle, figure: [
          label('TRIP', r(0, valTop - card, 60, 20), size: 20, family: _f, weight: 600, spacing: 2),
          readout('trip.unit', r(64, valTop - card, 60, 20), size: 20, family: _f, weight: 600, spacing: 2, color: 'ash'),
          readout('trip.value', r(0, valTop - card + 26, 300, 40), size: 40, family: _f, weight: 600),
        ]),
        label('ODO', r(_l + 360, valTop, 50, 20), size: 20, family: _f, weight: 600, spacing: 2, when: idle),
        readout('ride.unit', r(_l + 414, valTop, 60, 20), size: 20, family: _f, weight: 600, spacing: 2, color: 'ash', when: idle),
        readout('ride.odo', r(_l + 360, valTop + 26, 320, 40), size: 40, family: _f, weight: 600, when: idle),
        // The turn, under the speed, while navigation runs.
        _cell(r(_l, card, cardW, cardH), when: nav),
        _edge(r(_l, card, cardW, cardH), color: 'brand', when: nav),
        control('turnArrow', r(_l + 16, card + (cardH - 52) / 2, 52, 52), style: {'foreground': 'brand'}, when: nav),
        readout('nav.distance', r(_l + 82, card, 140, cardH), size: 48, family: _f, weight: 600, color: 'brand', lineHeight: null, when: nav),
        readout('nav.instruction', r(_l + 232, card, 300, cardH), size: 28, family: _f, weight: 600, lineHeight: null, when: nav),
        readout('nav.total', r(_l + 542, card, 96, cardH), size: 28, family: _f, weight: 600, spacing: 1, color: 'ash', lineHeight: null, when: nav),
        control('navClose', r(_l + cardW - 80, card, 80, cardH), when: nav),
        // The badge: Apex's slant is a parallelogram; a badge's ground the
        // check can measure is a rounded rect, so the mode's word is held
        // to the colour it stands on.
        control('modeBadge', r(_rx, _top, _rw, 80), style: {'fill': 'mode', 'radius': 6}, child: [
          readout('mode.label', r(48, 8, _rw - 96, 64), size: 64, family: _f, weight: 600, spacing: 4, color: 'ink', align: 'center'),
        ]),
        {
          'kind': 'pages',
          'id': 'apex-panel',
          'rect': r(_rx, panel, pageW, ApexLayout.panelHeight),
          'dot': {'active': 'brand', 'idle': 'slate'},
          'children': [
            [
              _cell(r(0, 0, pageW, pagesH)),
              _edge(r(0, 0, pageW, pagesH)),
              readout('battery.soc', r(24, 16, 300, 96), size: 96, family: _f, weight: 600),
              gauge('segments', 'battery.level', r(24, 122, 346, 24), count: 10, gap: 6, lean: 0.29, thickness: 24, track: 'slate', fill: 'bone', fillByLevel: true),
              readout('range.value', r(24, pagesH - 12 - 56, 120, 56), size: 56, family: _f, weight: 600),
              readout('range.unit', r(150, pagesH - 12 - 28, 50, 26), size: 26, family: _f, weight: 600, spacing: 2, color: 'ash'),
              readout('range.word', r(204, pagesH - 12 - 28, 190, 26), size: 26, family: _f, weight: 600, spacing: 2, color: 'ash'),
            ],
            [
              _cell(r(0, 0, pageW, pagesH)),
              _edge(r(0, 0, pageW, pagesH)),
              label('PERFORMANCE', r(24, 12, 300, 20), size: 20, family: _f, weight: 600, spacing: 3, color: 'brand'),
              ..._figure('POWER', 'power.kw', 24, 40, inner * 4 / 11),
              ..._figure('TORQUE', 'motor.torque', 24 + inner * 4 / 11, 40, inner * 3 / 11),
              ..._figure('RPM', 'motor.rpm', 24 + inner * 7 / 11, 40, inner * 4 / 11),
              gauge('segments', 'power.fraction', r(24, 114, 364, 12), count: 16, gap: 4, lean: 0.29, thickness: 12, track: 'slate', fill: 'bone', zones: [(0.625, 'brand')]),
              for (final (i, (name, bind)) in const [('MOTOR', 'motor.motorTemp'), ('MCU', 'motor.controllerTemp'), ('BMS', 'motor.bmsTemp'), ('PACK', 'motor.packTemp')].indexed)
                ..._figure(name, bind, 24 + i * inner / 4, pagesH - 12 - 62, inner / 4 - 4, size: 36),
            ],
            [
              _cell(r(0, 0, pageW, pagesH)),
              _edge(r(0, 0, pageW, pagesH)),
              label('TODAY', r(24, 12, 80, 20), size: 20, family: _f, weight: 600, spacing: 3, color: 'brand'),
              readout('today.efficiency', r(120, 4, 90, 28), size: 28, family: _f, weight: 600),
              readout('today.efficiencyUnit', r(214, 10, 80, 20), size: 20, family: _f, weight: 600, spacing: 1, color: 'ash'),
              ..._figure('DISTANCE', 'today.distance', 24, 38, inner / 3 - 8, size: 36),
              ..._figure('TOP', 'today.top', 24 + inner / 3, 38, inner / 3 - 8, size: 36),
              ..._figure('USED', 'today.used', 24 + 2 * inner / 3, 38, inner / 3 - 8, size: 36),
            ],
          ],
        },
        ..._bottomRow(),
        control('modePicker', r(_rx, panel, _rw, 432), style: {'radius': 4, 'fontFamily': _f, 'rowShape': 'slanted'}),
      ],
    },
    charging: [
      ..._band('charging.level', fill: 'charging'),
      readout('charging.status', r(_l, ApexLayout.bandTop + 48, 500, 28), size: 26, family: _f, weight: 600, spacing: 2, color: 'charging'),
      readout('charging.rateKw', r(_l + 1194 - 160, ApexLayout.bandTop + 48, 110, 28), size: 28, family: _f, weight: 600, spacing: 1, align: 'right'),
      label('KW', r(_l + 1194 - 44, ApexLayout.bandTop + 48, 44, 28), size: 28, family: _f, weight: 600, spacing: 1, color: 'bone'),
      readout('charging.soc', r(20, _top, 620, ApexLayout.heroTop + ApexLayout.heroHeight - _top), size: ApexLayout.heroTop + ApexLayout.heroHeight - _top, family: _f, weight: 600, spacing: -4, align: 'right', color: 'charging'),
      readout('charging.tenth', r(652, ApexLayout.heroTop + 190, 60, 36), size: 36, family: _f, weight: 600, spacing: 3, color: 'ash'),
      label('%', r(714, ApexLayout.heroTop + 190, 40, 36), size: 36, family: _f, weight: 600, spacing: 3),
      slant(r(_l, ApexLayout.slashTop, cardW, 14), fill: 'brand'),
      _cell(r(_l, card, cardW, cardH)),
      _edge(r(_l, card, cardW, cardH), color: 'charging'),
      ..._figure('FULL AT', 'charging.fullAt', _l + 20, valTop, 160, color: 'charging'),
      ..._figure('ADDED', 'charging.addedKwh', _l + 190, valTop, 108),
      label('KWH', r(_l + 300, valTop + 44, 50, 20), size: 20, family: _f, weight: 600),
      ..._figure('STARTED', 'charging.started', _l + 360, valTop, 200, size: 32),
      shape('rrect', r(_rx, _top, _rw, ApexLayout.badgeTop + ApexLayout.badgeHeight - _top), fill: 'mode', radius: 6),
      readout('mode.label', r(_rx + 48, _top + 8, _rw - 96, 56), size: 56, family: _f, weight: 600, spacing: 4, color: 'ink', align: 'center'),
      _cell(r(_rx, panel, pageW, pagesH)),
      _edge(r(_rx, panel, pageW, pagesH)),
      label('CHARGE', r(_rx + 24, panel + 12, 120, 20), size: 20, family: _f, weight: 600, spacing: 3, color: 'brand'),
      ..._figure('RANGE', 'range.value', _rx + 24, panel + 40, inner / 2, size: 64),
      ..._figure('PACK', 'charging.packTemp', _rx + 24 + inner / 2, panel + 40, inner / 2, size: 64),
      control('chargeLimitKey', r(_rx + 24, panel + pagesH - 92, inner, 80), child: [
        shape('rect', r(0, 0, 4, 80), fill: 'brand'),
        label('LIMIT', r(18, 8, 120, 20), size: 20, family: _f, weight: 600, spacing: 2, color: 'brand'),
        readout('charging.limit', r(18, 34, 200, 36), size: 36, family: _f, weight: 600),
      ]),
      ..._bottomRow(),
    ],
    lock: {
      // In the pack's face (x 96 on), not Apex's (x 40): where the keys and
      // the face stand is core's, and a pack cannot move them.
      'elements': [
        label('LOCKED', r(0, 12, 160, 26), size: 26, family: _f, weight: 600, spacing: 4, color: 'brand'),
        readout('lock.time', r(0, 44, 580, 190), size: 170, family: _f, weight: 600),
        readout('lock.date', r(4, 238, 576, 30), size: 30, family: _f, weight: 600, spacing: 3, color: 'ash', upperCase: true),
        slant(r(0, 292, 580, 12), fill: 'brand'),
        readout('lock.soc', r(0, 316, 184, 84), size: 80, family: _f, weight: 600),
        readout('lock.range', r(196, 316, 156, 84), size: 80, family: _f, weight: 600),
        readout('lock.unit', r(356, 362, 60, 30), size: 30, family: _f, weight: 600, spacing: 2, color: 'ash'),
        label('RANGE', r(420, 362, 120, 30), size: 30, family: _f, weight: 600, spacing: 2),
        gauge('segments', 'lock.level', r(0, 404, 580, 26), count: 10, gap: 6, lean: 0.29, thickness: 26, track: 'slate', fill: 'bone', fillByLevel: true),
        // Clear of core's handlebar note (y 552 on the screen).
        readout('lock.charge', r(0, 434, 580, 28), size: 24, family: _f, weight: 600, spacing: 2, color: 'charging', upperCase: true),
      ],
    },
  );
}
