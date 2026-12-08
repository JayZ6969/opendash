// Apex as pack elements, in ApexLayout's coordinates: every rect is where
// the theme's own widgets laid the thing out (a cell's content starts 4 px
// of edge and its padding in from the cell).
import 'package:opendash/themes/engine/theme_api.dart' show DashSkin;

import 'ports.dart';

const _f = 'Barlow Condensed';

/// ApexLayout.
const _l = 40.0, _leftW = 720.0, _rx = 820.0, _rw = 420.0;
const _bandTop = 84.0, _heroTop = 188.0, _heroH = 300.0, _badgeH = 96.0, _panelTop = 296.0, _panelH = 344.0, _pagesH = 264.0;
const _slashTop = 502.0, _card = 528.0, _cardH = 100.0, _rowTop = 648.0, _rowH = 96.0;

Map<String, Object?> _cell(List<num> rect, {String edge = 'slate', Object? when, String? id}) => shape('rrect', rect, fill: 'inkLift', radius: 4, edge: edge, when: when, id: id);

Map<String, Object?> _t(String bind, List<num> rect, num size, {String color = 'bone', num? spacing, String align = 'left', String? valign, Object? when, Object? suffix, int weight = 600, int? lines, String? colorParked, bool upperCase = false, bool shrink = false, String? id}) =>
    readout(bind, rect, id: id, size: size, family: _f, weight: weight, color: color, spacing: spacing, align: align, valign: valign, when: when, suffix: suffix, lines: lines, colorParked: colorParked, upperCase: upperCase, shrink: shrink);

Map<String, Object?> _w(String text, List<num> rect, num size, {String color = 'ash', num? spacing, Object? when, Object? suffix, String align = 'left', String? id}) =>
    label(text, rect, id: id, size: size, family: _f, weight: 600, color: color, spacing: spacing, when: when, suffix: suffix, align: align);

/// A unit after a value, as ApexReadout sets it: 4 px on, 20 px, ash.
Map<String, Object?> _unit({String? bind, String? text}) => sfx(bind: bind, text: text, size: 20, gap: 4);

/// A label over a value (ApexReadout): 20, 6, then the value [size] tall,
/// as one group named [id], its value [valueId].
List<Object?> _figure(String caption, String bind, num x, num y, num w, {num size = 40, Object? unit, String color = 'bone', String captionColor = 'ash', Object? when, Object? captionSuffix, String? id, String? valueId}) => [
      together(r(x, y, w, size + 26), when: when, id: id, [
        _w(caption, r(0, 0, w, 20), 20, spacing: 2, color: captionColor, suffix: captionSuffix),
        _t(bind, r(0, 26, w, size), size, color: color, suffix: unit, id: valueId),
      ]),
    ];

/// The same with the caption read from a binding.
List<Object?> _bound(String captionBind, String bind, num x, num y, num w, {num size = 40, Object? unit, Object? when, Object? captionSuffix, String? id, String? valueId}) => [
      together(r(x, y, w, size + 26), when: when, id: id, [
        _t(captionBind, r(0, 0, w, 20), 20, color: 'ash', spacing: 2, suffix: captionSuffix),
        _t(bind, r(0, 26, w, size), size, suffix: unit, id: valueId),
      ]),
    ];

List<Object?> _band(String bind, {required String fill, List<(num, String)> zones = const [], String? regenFill, bool roundUp = false, String? id}) => [
      gauge('segments', bind, r(_l, _bandTop, 1194, 40), count: 30, gap: 6, lean: 0.29, radius: 4, thickness: 40, track: 'slate', fill: fill, zones: zones, regenFill: regenFill, roundUp: roundUp, id: id),
    ];

/// Media, then the shortcut, APPS, SETTINGS and the trunk (ApexBottomRow).
/// With no shortcut chosen the media tab takes its room.
List<Object?> _bottomRow() {
  const gap = 10.0, shortcutW = 200.0, appsW = 150.0, settingsW = 170.0, trunkW = 120.0, width = 1200.0;
  const key = {'fill': 'inkLift', 'foreground': 'bone', 'radius': 4, 'fontFamily': _f, 'labelSize': 26, 'onGround': true};
  // The column: title 28, 4, artist 22, 8, the line 4.
  const col = (_rowH - 66) / 2;
  List<Object?> media(double mediaW, String when) {
    final textW = mediaW - 22 - 8 - 256 - 12;
    return [
      _cell(r(_l, _rowTop, mediaW, _rowH), when: when, id: 'apex-media'),
      control('volumeKey', r(_l + 22, _rowTop, textW, _rowH), when: when, child: [
        _t('media.title', r(0, col, textW, 28), 28),
        _t('media.subtitle', r(0, col + 32, textW, 22), 22, color: 'ash', weight: 400),
        // No track: the theme's line is as long as the track has played.
        gauge('bar', 'media.progress', r(0, col + 62, textW, 4), fill: 'brand', thickness: 4),
      ]),
      control('mediaTransport', r(_l + mediaW - 8 - 256, _rowTop + (_rowH - 80) / 2, 256, 80), when: when, style: {
        'fill': 'slate',
        'foreground': 'bone',
        'radius': 4,
        'primary': {'fill': 'brand', 'foreground': 'ink', 'radius': 4},
      }),
    ];
  }

  const rest = appsW + settingsW + trunkW + 3 * gap;
  return [
    ...media(width - rest - shortcutW - gap, 'shortcutSet'),
    ...media(width - rest, 'shortcutNone'),
    control('shortcutKey', r(_l + width - rest - shortcutW, _rowTop, shortcutW, _rowH), when: 'shortcutSet', style: {...key, 'foreground': 'brand', 'border': 'brand'}),
    control('appsKey', r(_l + width - rest + gap, _rowTop, appsW, _rowH), style: key),
    control('settingsKey', r(_l + width - trunkW - gap - settingsW, _rowTop, settingsW, _rowH), style: key),
    control('trunkKey', r(_l + width - trunkW, _rowTop, trunkW, _rowH), style: key),
  ];
}

Map<String, Object?> apexPack(DashSkin t) {
  // A cell's content: 4 px of edge and 20 of padding in.
  const cx = _l + 24, cw = _leftW - 44;
  // A label over its value, 66 tall, in the middle of the card.
  const top = _card + (_cardH - 66) / 2;
  const idle = 'navIdle', nav = 'navActive';
  // A page's content: 4 of edge and 24 in, 16 short of the right, 12 down.
  const px = 28.0, pw = _rw - 44, pBottom = _pagesH - 12;
  final asideUnit = [sfx(bind: 'range.unit', size: 20, spacing: 2, space: true)];
  return packFrom(
    t,
    blurb: 'An orange-on-black race face',
    note: 'After Apex by Hrishikesh (Samarth Technologies).',
    thirdParty: const [
      {'what': 'Apex, the look', 'author': 'Hrishikesh (Samarth Technologies)', 'license': 'MIT'},
      {'what': 'Barlow Condensed', 'author': 'The Barlow Project Authors', 'license': 'OFL-1.1'},
    ],
    dash: {
      'elements': [
        // The power band: white, then Apex's orange from 18 of 30, the last
        // four core's redline; regen in the charging colour.
        ..._band('power.fraction', fill: 'bone', zones: [(0.6, 'brand'), (0.866, 'redline')], regenFill: 'charging', id: 'apex-power'),
        _t('power.shortWord', r(_l, _bandTop + 49, 300, 26), 26, color: 'ash', spacing: 2, id: 'apex-power-label'),
        _t('power.magnitude', r(_l + 1194 - 300, _bandTop + 48, 300, 28), 28, spacing: 1, align: 'right', id: 'apex-power-value', suffix: sfx(text: 'KW', size: 28, color: 'bone', spacing: 1, space: true)),
        _t('hero.text', r(20, _heroTop, 620, _heroH), 300, spacing: -4, align: 'right', colorParked: 'brand', id: 'apex-hero'),
        // The unit under a speed only; the state word under it, or in its
        // place beside P, R and H.
        _t('hero.unit', r(652, _heroTop + 190, 160, 36), 36, color: 'ash', spacing: 3, when: 'heroSpeed', id: 'apex-caption'),
        _t('hero.stacked', r(652, _heroTop + 234, 160, 60), 28, color: 'accent', spacing: 3, valign: 'top', when: 'heroSpeed'),
        _t('hero.stacked', r(652, _heroTop + 198, 160, 60), 28, color: 'accent', spacing: 3, valign: 'top', when: 'heroLetter'),
        slant(r(_l, _slashTop, _leftW, 14), fill: 'brand', id: 'apex-slash'),
        // The trip (a tap switches it to this ride; the mark resets it) and
        // the odometer; battery and range beside them while the panel is
        // off its battery page.
        _cell(r(_l, _card, _leftW, _cardH), when: idle, id: 'apex-stats'),
        control('trip', r(cx, _card, cw / 4, _cardH), when: idle, style: {
          'flow': 'left'
        }, figure: [
          _t('trip.word', r(0, 0, cw / 4, 20), 20, color: 'ash', spacing: 2, suffix: sfx(bind: 'trip.unit', size: 20, spacing: 2, space: true)),
          _t('trip.value', r(0, 26, cw / 4, 40), 40, id: 'apex-trip'),
        ], reset: [
          glyph('reset', r(0, 0, 28, 28), color: 'brand', id: 'apex-trip-reset-mark'),
        ]),
        for (final (x, w, cond) in [(cx + cw / 2, cw / 2, 'batteryAsideOff'), (cx + cw / 4, cw / 4, 'batteryAside')])
          ..._figure('ODO', 'ride.odo', x, top, w, when: [idle, cond], captionSuffix: sfx(bind: 'ride.unit', size: 20, spacing: 2, space: true)),
        ..._figure('BATTERY', 'battery.soc', cx + cw / 2, top, cw / 4, when: [idle, 'batteryAside'], id: 'apex-battery-aside'),
        ..._bound('range.word', 'range.value', cx + 3 * cw / 4, top, cw / 4, when: [idle, 'batteryAside'], captionSuffix: asideUnit, id: 'apex-range-aside'),
        // The turn, under the speed, while navigation runs.
        _cell(r(_l, _card, _leftW, _cardH), edge: 'brand', when: nav, id: 'apex-nav'),
        control('turnArrow', r(_l + 20, _card + (_cardH - 52) / 2, 52, 52), style: {'foreground': 'brand', 'fill': 'inkLift'}, when: nav),
        _t('nav.distance', r(_l + 86, _card, 140, _cardH), 48, color: 'brand', shrink: true, when: nav, id: 'apex-nav-distance'),
        // The theme gives the instruction what the route's totals leave: here
        // the totals have 174 px ("7.6 km · 23 min"), and shrink if they ever need more.
        _t('nav.instruction', r(_l + 236, _card, 224, _cardH), 28, lines: 2, when: nav),
        _t('nav.totals', r(_l + 466, _card, 174, _cardH), 28, color: 'ash', spacing: 1, align: 'right', shrink: true, when: nav, id: 'apex-nav-totals'),
        control('navClose', r(_l + _leftW - 80, _card, 80, _cardH), when: nav),
        control('modeBadge', r(_rx, _heroTop, _rw, _badgeH), child: [
          slant(r(0, 0, _rw, _badgeH), fill: 'mode'),
          _t('mode.label', r(48, 16, _rw - 96, 64), 64, color: 'ink', spacing: 4, align: 'center', id: 'apex-mode-label'),
        ]),
        {
          'kind': 'pages',
          'id': 'apex-panel',
          'rect': r(_rx, _panelTop, _rw, _panelH),
          'dot': {'active': 'brand', 'idle': 'slate', 'shape': 'dash'},
          'names': ['battery', 'performance', 'today'],
          'trip': 2,
          'children': [
            [
              _cell(r(0, 0, _rw, _pagesH), id: 'apex-battery'),
              _t('battery.value', r(px, 16, pw, 96), 96, id: 'apex-soc', suffix: sfx(text: '%', size: 36, keep: true)),
              gauge('segments', 'battery.level', r(px, 122, 364, 24), count: 10, gap: 6, lean: 0.29, radius: 4, thickness: 24, track: 'slate', fill: 'bone', fillByLevel: true, roundUp: true),
              _t('range.value', r(px, pBottom - 56, pw, 56), 56, valign: 'bottom', id: 'apex-range', suffix: sfx(bind: 'range.unitWord', size: 26, spacing: 2, gap: 8, keep: true)),
            ],
            [
              _cell(r(0, 0, _rw, _pagesH), id: 'apex-performance'),
              _w('PERFORMANCE', r(px, 12, 300, 20), 20, spacing: 3, color: 'brand'),
              ..._bound('power.word', 'power.magnitude', px, 40, pw * 4 / 11, unit: _unit(text: 'KW'), id: 'apex-perf-power'),
              ..._figure('TORQUE', 'motor.torque', px + pw * 4 / 11, 40, pw * 3 / 11, unit: _unit(text: 'NM'), id: 'apex-perf-torque'),
              ..._figure('RPM', 'motor.rpm', px + pw * 7 / 11, 40, pw * 4 / 11, id: 'apex-perf-rpm'),
              gauge('segments', 'power.fraction', r(px, 114, 364, 12), count: 16, gap: 4, lean: 0.29, radius: 4, thickness: 12, track: 'slate', fill: 'bone', zones: [(0.625, 'brand'), (0.875, 'redline')], regenFill: 'charging', id: 'apex-perf-bar'),
              for (final (i, part) in const ['motor', 'controller', 'bms', 'pack'].indexed)
                ..._bound('motor.${part}Label', 'motor.${part}Temp', px + i * pw / 4, pBottom - 62, pw / 4, size: 36, unit: _unit(bind: 'motor.tempUnit'), valueId: 'apex-temp-$part'),
            ],
            [
              _cell(r(0, 0, _rw, _pagesH), id: 'apex-today'),
              // TODAY alone, or on the baseline of the day's efficiency
              // beside it (28 px), which sets the rows 8 px lower.
              _w('TODAY', r(px, 12, 80, 20), 20, spacing: 3, color: 'brand', when: 'todayUnrated'),
              _w('TODAY', r(px, 12 + 0.8333 * 8, 80, 20), 20, spacing: 3, color: 'brand', when: 'todayRated'),
              _t('today.efficiency', r(px + 81, 12, 260, 28), 28, when: 'todayRated', id: 'apex-today-efficiency', suffix: sfx(bind: 'today.efficiencyUnit', size: 20, spacing: 1, gap: 4)),
              for (final (cond, y) in const [('todayUnrated', 38.0), ('todayRated', 46.0)]) ...[
                for (final (i, (name, bind, unit, id)) in const [('THIS RIDE', 'today.rideDistance', 'today.distanceUnit', 'ride'), ('DISTANCE', 'today.distance', 'today.distanceUnit', 'distance'), ('TOP', 'today.top', 'today.speedUnit', 'top')].indexed)
                  ..._figure(name, bind, px + i * pw / 3, y, pw / 3 - 8, size: 36, unit: _unit(bind: unit), when: cond, valueId: 'apex-today-$id'),
                ..._figure('USED', 'today.used', px, y + 70, pw / 3 - 8, size: 36, unit: _unit(text: 'KWH'), when: cond, valueId: 'apex-today-used'),
                ..._figure('REGEN', 'today.regen', px + pw / 3, y + 70, pw / 3 - 8, size: 36, color: 'charging', unit: _unit(bind: 'today.distanceUnit'), when: cond, valueId: 'apex-today-regen'),
                ..._figure('AVG', 'today.average', px + 2 * pw / 3, y + 70, pw / 3 - 8, size: 36, unit: _unit(bind: 'today.speedUnit'), when: cond, valueId: 'apex-today-avg'),
              ],
              block('todayModes', r(px, pBottom - 64, pw, 64), family: _f, id: 'apex-mode'),
            ],
          ],
        },
        ..._bottomRow(),
        // Over the panel while open.
        control('modePicker', r(_rx, _panelTop, _rw, _panelH), style: {'radius': 4, 'fontFamily': _f, 'rowShape': 'slanted'}),
      ],
    },
    charging: [
      ..._band('charging.level', fill: 'charge', roundUp: true, id: 'apex-charge-band'),
      _t('charging.line', r(_l, _bandTop + 49, 500, 26), 26, color: 'charge', spacing: 2, id: 'apex-charge-status'),
      _t('charging.rateKw', r(_l + 1194 - 300, _bandTop + 48, 300, 28), 28, spacing: 1, align: 'right', id: 'apex-charge-rate', suffix: sfx(text: 'KW', size: 28, color: 'bone', spacing: 1, space: true)),
      _t('charging.soc', r(20, _heroTop, 620, _heroH), 300, spacing: -4, align: 'right', color: 'charge', id: 'apex-hero'),
      _t('charging.tenthSign', r(652, _heroTop + 190, 160, 36), 36, color: 'ash', spacing: 3, id: 'apex-charge-unit'),
      _t('charging.fullWord', r(652, _heroTop + 234, 160, 28), 28, color: 'eco', spacing: 3),
      slant(r(_l, _slashTop, _leftW, 14), fill: 'brand', id: 'apex-slash'),
      _cell(r(_l, _card, _leftW, _cardH), edge: 'charge', id: 'apex-charge-card'),
      // When it will be done, what went in, when it began: as many cells as
      // there is to say, evenly across the card.
      for (final (cond, cells) in const [
        ('chargeBelow80', ['80', 'full', 'added', 'started']),
        ('chargeTimed', ['full', 'added', 'started']),
        ('chargeFull', ['done', 'added', 'started']),
        ('chargeIdle', ['added', 'started']),
      ])
        for (final (i, cell) in cells.indexed)
          ...switch (cell) {
            '80' => _figure('80% AT', 'charging.to80At', cx + i * cw / cells.length, top, cw / cells.length, color: 'charging', when: cond, valueId: 'apex-charge-80'),
            'full' => _figure('FULL AT', 'charging.fullAt', cx + i * cw / cells.length, top, cw / cells.length, color: 'charging', when: cond, valueId: 'apex-charge-full'),
            'done' => _figure('BATTERY', 'charging.fullWord', cx + i * cw / cells.length, top, cw / cells.length, color: 'eco', when: cond, valueId: 'apex-charge-done'),
            'added' => _figure('ADDED', 'charging.addedKwh', cx + i * cw / cells.length, top, cw / cells.length, unit: _unit(text: 'KWH'), when: cond, valueId: 'apex-charge-added'),
            _ => _figure('STARTED', 'charging.started', cx + i * cw / cells.length, top, cw / cells.length, size: 32, when: cond, valueId: 'apex-charge-started'),
          },
      // Not a key: the mode cannot change on the charger.
      slant(r(_rx, _heroTop, _rw, _badgeH), fill: 'mode', id: 'apex-charge-badge'),
      _t('mode.label', r(_rx + 28, _heroTop + 20, _rw - 56, 56), 56, color: 'ink', spacing: 4, align: 'center'),
      {
        'kind': 'pages',
        'id': 'apex-charge-panel',
        'rect': r(_rx, _panelTop, _rw, _panelH),
        'dot': {'active': 'brand', 'idle': 'slate', 'shape': 'dash'},
        'children': [
          [
            _cell(r(0, 0, _rw, _pagesH), id: 'apex-charge-info'),
            _w('CHARGE', r(px, 12, 120, 20), 20, spacing: 3, color: 'brand'),
            ..._bound('range.word', 'range.value', px, 40, pw / 2, size: 64, unit: sfx(bind: 'range.unit', size: 20, gap: 4, keep: true), id: 'apex-charge-range'),
            ..._figure('PACK', 'charging.packTemp', px + pw / 2, 40, pw / 2, size: 64, unit: _unit(bind: 'charging.tempUnit'), id: 'apex-charge-pack'),
            shape('rect', r(px, pBottom - 80, 4, 80), fill: 'slate'),
            ..._figure('CHARGER', 'charging.charger', px + 18, pBottom - 71, 160, size: 36, id: 'apex-charge-charger'),
            control('chargeLimitKey', r(px + (pw - 10) / 2 + 10, pBottom - 80, (pw - 10) / 2, 80), child: [
              shape('rect', r(0, 0, 4, 80), fill: 'brand'),
              _w('LIMIT · EDIT', r(18, 9, 160, 20), 20, spacing: 2, color: 'brand'),
              _t('charging.limitWord', r(18, 35, 160, 36), 36, id: 'apex-charge-limit'),
            ]),
          ],
          [
            _cell(r(0, 0, _rw, _pagesH), id: 'apex-ranges'),
            block('chargeRanges', r(px, 12, pw, 240), family: _f, slanted: true, accent: 'brand', id: 'apex-range'),
          ],
          [
            _cell(r(0, 0, _rw, _pagesH)),
            block('chargeHistory', r(px, 12, pw, 240), family: _f, accent: 'brand', id: 'apex-history'),
          ],
        ],
      },
      ..._bottomRow(),
    ],
    lock: {
      'elements': [
        glyph('lock', r(0, 12, 26, 26), color: 'brand'),
        _w('LOCKED', r(36, 12, 200, 26), 26, spacing: 4, color: 'brand', id: 'lock-apex-tag'),
        _t('lock.time', r(0, 44, 636, 190), 190, id: 'lock-time'),
        _t('lock.date', r(4, 238, 600, 30), 30, color: 'ash', spacing: 3, upperCase: true, id: 'lock-date'),
        slant(r(0, 292, 600, 12), fill: 'brand'),
        // Battery and range on one baseline, the range following the battery.
        _t('lock.value', r(0, 316, 636, 84), 80, valign: 'bottom', id: 'lock-soc', suffix: [
          sfx(text: '%', size: 34, keep: true),
          sfx(bind: 'lock.range', size: 80, color: 'bone', gap: 44, keep: true, id: 'lock-range'),
          sfx(bind: 'lock.unitWord', size: 30, spacing: 2, gap: 8, keep: true, id: 'lock-range-caption'),
        ]),
        gauge('segments', 'lock.level', r(0, 412, 594, 26), count: 10, gap: 6, lean: 0.29, radius: 4, thickness: 26, track: 'slate', fill: 'bone', fillByLevel: true, roundUp: true, id: 'lock-apex-segments'),
        glyph('bolt', r(0, 460, 26, 26), color: 'charging', follows: 'lock.charge'),
        _t('lock.charge', r(32, 461, 560, 24), 24, color: 'charging', spacing: 2, upperCase: true, id: 'lock-charge-status'),
      ],
    },
  );
}
