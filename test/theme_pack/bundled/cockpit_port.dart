// Cockpit as pack elements, in the coordinates its code theme used
// (CockpitLayout and CockpitChevronPainter, deleted 2026-12-08). The
// chevrons are band gauges between their outer and inner edges; their
// scale is core's (ticks every 10 of the binding's scale, numerals every
// 20); the mode bars, wings and separators are shapes with fades and soft
// edges.
import 'ports.dart';

const _f = 'Chakra Petch';
const _side = 32.0, _touch = 80.0, _keyW = 184.0, _shortcutW = 216.0, _keyTop = 168.0, _trunkTop = 260.0;
const _cl = 445.0, _cw = 390.0;
const _meterTop = 532.0, _meterW = 248.0, _rowTop = 680.0, _rowH = 80.0;
const _navLeft = 420.0, _navW = 440.0, _navH = 96.0, _slotTop = 356.0;

const _key = {'fill': 'inkLift', 'border': 'slate', 'foreground': 'bone', 'radius': 14, 'fontFamily': _f, 'labelSize': 22};

/// The chevrons' edges on the canvas: outer, then inner, foot to head.
const _lo = [[405.0, 650.0], [240.0, 384.0], [405.0, 120.0]];
const _li = [[485.0, 650.0], [335.0, 384.0], [485.0, 120.0]];
const _ro = [[875.0, 650.0], [1040.0, 384.0], [875.0, 120.0]];
const _ri = [[795.0, 650.0], [945.0, 384.0], [795.0, 120.0]];

List<double> _on(List<List<double>> pts, double t) {
  final c = t.clamp(0.0, 1.0);
  final (a, b, u) = c <= 0.5 ? (pts[0], pts[1], c * 2) : (pts[1], pts[2], (c - 0.5) * 2);
  return [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u];
}

List<List<num>> _rel(List<List<double>> pts, num x, num y) => [for (final p in pts) [p[0] - x, p[1] - y]];

Map<String, Object?> _ticks(String bind, {required bool numerals}) => {
      if (numerals) ...{'step': 10, 'every': 2} else ...{'count': 4, 'minor': 1},
      'color': 'bone',
      'length': 29,
      'width': 2.4,
      'numerals': numerals,
      'size': 22,
      'weight': 700,
      'family': _f,
      'inset': 18,
    };

/// Both chevrons: speed (or the charge) on the left, power (or the charge)
/// on the right.
List<Object?> _chevrons({required String left, required String right, required String fill, required double fade, bool charging = false}) => [
      {
        ...gauge('band', left, r(240, 120, 245, 530), points: _rel(_lo, 240, 120), track: fill, fill: fill, entrance: charging ? null : 'sweep'),
        'inner': _rel(_li, 240, 120),
        'fade': [fade, 0.85],
        'head': 'bone',
        'glow': 8,
        'rail': 'bone',
        'ticks': _ticks(left, numerals: true),
        if (charging) 'flow': true,
      },
      {
        ...gauge('band', right, r(795, 120, 245, 530), points: _rel(_ro, 795, 120), track: fill, fill: fill, regenFill: charging ? null : 'charging', entrance: charging ? null : 'sweep'),
        'inner': _rel(_ri, 795, 120),
        'fade': [fade, 0.85],
        'head': 'bone',
        'glow': 8,
        'rail': 'bone',
        'ticks': _ticks(right, numerals: charging),
        if (charging) 'flow': true,
      },
    ];

Map<String, Object?> _poly(List<List<double>> pts, {required String fill, Object? fade, num? blur, String? appearance, num? opacity}) {
  final xs = [for (final p in pts) p[0]], ys = [for (final p in pts) p[1]];
  final x = xs.reduce((a, b) => a < b ? a : b), y = ys.reduce((a, b) => a < b ? a : b);
  final w = xs.reduce((a, b) => a > b ? a : b) - x, h = ys.reduce((a, b) => a > b ? a : b) - y;
  return {
    ...shape('poly', r(x, y, w, h), fill: fill, points: _rel(pts, x, y)),
    'fade': ?fade,
    'blur': ?blur,
    'appearance': ?appearance,
    'opacity': ?opacity,
  };
}

Map<String, Object?> _line(num x0, num y, num x1, {required String color, required num width, num? opacity, Object? fade, num? blur, String? appearance}) {
  final l = x0 < x1 ? x0 : x1, w = (x1 - x0).abs();
  return {
    ...shape('line', r(l, y - width / 2, w, width), fill: color, strokeWidth: width),
    'opacity': ?opacity,
    'fade': ?fade,
    'blur': ?blur,
    'appearance': ?appearance,
  };
}

/// What never moves with the speed, in [c]: the glow blades under each
/// chevron, the mode bars beside them, the wings and the separators.
List<Object?> _decor(String c) {
  final out = <Object?>[];
  for (final right in [false, true]) {
    final o = right ? _ro : _lo, i = right ? _ri : _li;
    final dir = right ? -1.0 : 1.0;
    // The glow blade over the chevron's foot.
    final reach = right ? 0.38 : 0.36;
    out.add(_poly([_on(o, 0), _on(o, reach), _on(i, reach), _on(i, 0)],
        fill: c, fade: {'to': 'top', 'opacity': right ? [0.22, 0.42, 0] : [0.20, 0.38, 0], 'stops': [0, 0.45, 1]}));
    // The mode bar beside the inner edge, soft under crisp.
    List<double> at(double t, double dx) {
      final p = _on(i, t);
      return [p[0] + dir * dx, p[1]];
    }

    final bar = [at(0.06, 14), at(0.5, 14), at(0.94, 14), at(0.94, 40), at(0.5, 40), at(0.06, 40)];
    out.add(_poly(bar, fill: c, blur: 10, fade: {'to': 'top', 'opacity': [0.04, 0.48, 0.72], 'stops': [0, 0.45, 1]}));
    out.add(_poly(bar, fill: c, fade: {'to': 'top', 'opacity': [0.14, 0.62, 0.96], 'stops': [0, 0.42, 1]}));
    // The top wing: white, then a dash of the mode's colour.
    final top = o[2];
    out.add(_line(top[0], top[1], top[0] + dir * 50, color: 'bone', width: 2.4));
    final dash = top[0] + dir * 55;
    out.add(shape('rect', r(right ? dash - 45 : dash, top[1] - 1.5, 45, 3), fill: c));
    // The bottom wing and its line in the mode's colour.
    final foot = o[0];
    out.add(_line(foot[0], foot[1], foot[0] + dir * 74, color: 'bone', width: 1.5, opacity: 0.45));
    out.add(_line(foot[0] + dir * 32, foot[1] + 8, foot[0] + dir * 105, color: c, width: 2, opacity: 0.75));
    // The separator out to the edge, fading at both ends, glowing by night.
    final s0 = foot[0] + dir * -54, s1 = right ? 1220.0 : 60.0;
    final toEdge = right ? 'right' : 'left';
    out.add(_line(s0, foot[1], s1, color: c, width: 10, blur: 10, appearance: 'dark', fade: {'to': toEdge, 'opacity': [0, 0.72, 0.30, 0], 'stops': [0, 0.18, 0.6, 1]}));
    out.add(_line(s0, foot[1], s1, color: c, width: 2.6, blur: 3, appearance: 'dark', fade: {'to': toEdge, 'opacity': [0, 0.88, 0.40, 0], 'stops': [0, 0.16, 0.58, 1]}));
    out.add(_line(s0, foot[1], s1, color: 'bone', width: 1.6, fade: {'to': toEdge, 'opacity': [0, 0.72, 0.25, 0], 'stops': [0, 0.14, 0.58, 1]}));
  }
  return out;
}

/// Three slanted bars, fading to the right, centred over the speed.
List<Object?> _emblem(String c, {num x = 597, num y = 92, double scale = 1}) {
  const h = 28.0, slant = 15.0, w = 16.0, gap = 7.0;
  return [
    for (final (i, a) in const [1.0, 0.7, 0.45].indexed)
      {
        ...shape('poly', r(x + (i * (w + gap) + 2) * scale, y, (slant + w) * scale, h * scale), fill: c, points: [
          [0, 0],
          [slant * scale, h * scale],
          [(slant + w) * scale, h * scale],
          [w * scale, 0],
        ]),
        if (a < 1) 'opacity': a,
      },
  ];
}

Map<String, Object?> _t(String bind, List<num> rect, num size, {String color = 'bone', String align = 'left', num? spacing, num? lineHeight, Object? when, Object? suffix, String? id, bool upperCase = false, int? lines, bool shrink = false, String? valign}) =>
    readout(bind, rect, size: size, family: _f, weight: 700, color: color, align: align, spacing: spacing, lineHeight: lineHeight, when: when, suffix: suffix, id: id, upperCase: upperCase, lines: lines, shrink: shrink, valign: valign);

List<Object?> _battery(String figure, {required String id, String? tenth}) => [
      gauge('segments', figure == 'charging.soc' ? 'charging.level' : 'battery.level', r(_side, _rowTop + 36, 134, 8),
          count: 6, gap: 4, thickness: 8, lean: 0.48, track: 'slate', fill: figure == 'charging.soc' ? 'charging' : 'bone', fillByLevel: true, roundUp: true, id: figure == 'charging.soc' ? null : 'cockpit-battery-bar'),
      _t(figure, r(_side + 150, _rowTop, 220, _rowH), 36, valign: 'center', id: id, suffix: tenth == null ? null : [sfx(bind: tenth, size: 36, color: 'bone'), sfx(text: '%', size: 36, color: 'bone')]),
    ];

Map<String, Object?> _range(String id, {String? caption}) =>
    _t('range.value', r(1280 - _side - 400, _rowTop, 400, _rowH), 36, align: 'right', valign: 'center', id: id, suffix: sfx(bind: 'range.unitWord', size: 22, spacing: 1.2, gap: 8, id: caption));

/// The speed and the word under it, raised while a route or a track shows.
List<Object?> _hero() {
  List<Object?> at(num top, num wordTop, Object when) => [
        _t('hero.text', top < 290 ? r(495, top, 290, 134) : r(_cl, top, _cw, 134), 152, align: 'center', spacing: -2, lineHeight: 0.88, when: when, id: 'cockpit-speed'),
        _t('hero.caption', r(_cl, wordTop - 2, _cw, 30), 22, color: 'ash', align: 'center', spacing: 1.4, when: when, id: 'cockpit-word'),
      ];
  return [
    ...at(184, 322, 'navActive'),
    ...at(184, 322, ['navIdle', 'mediaHasTrack']),
    ...at(290, 428, ['navIdle', 'mediaNone']),
  ];
}

/// The turn: the arrow, the distance and the route left, the instruction,
/// core's close.
List<Object?> _nav() => [
      shape('rrect', r(_navLeft, _slotTop, _navW, _navH), fill: 'inkLift', stroke: 'slate', strokeWidth: 2, radius: 14, when: 'navActive', id: 'cockpit-nav'),
      control('turnArrow', r(_navLeft + 14, _slotTop + 20, 56, 56), style: {'foreground': 'brand', 'fill': 'inkLift'}, when: 'navActive'),
      _t('nav.distance', r(_navLeft + 82, _slotTop + 8, 150, 42), 32, color: 'brand', when: 'navActive', shrink: true, id: 'cockpit-nav-distance'),
      _t('nav.totals', r(_navLeft + 236, _slotTop + 22, 120, 26), 20, color: 'ash', when: 'navActive', shrink: true, id: 'cockpit-nav-totals'),
      _t('nav.instruction', r(_navLeft + 82, _slotTop + 52, 274, 30), 22, when: 'navActive', id: 'cockpit-nav-instruction'),
      control('navClose', r(_navLeft + _navW - 82, _slotTop + 2, _touch, _navH - 4), style: {'foreground': 'ash'}, when: 'navActive'),
    ];

List<Object?> _media(num top, Object when) => [
      _t('media.title', r(450, top, 380, 30), 22, align: 'center', when: when, id: 'cockpit-media-title'),
      control('mediaTransport', r(512, top + 34, 256, _touch), when: when, style: {
        'fill': 'inkLift',
        'border': 'slate',
        'foreground': 'bone',
        'radius': 14,
        'primary': {'fill': 'brand', 'foreground': 'ink', 'radius': 14},
      }),
    ];

/// The temperature card, only while a part is warm or hot: the part core
/// picked, or all four by the rider's tap, each in its level's colour.
List<Object?> _temps() {
  const x = 1280 - _side - _keyW;
  List<Object?> part(String label, String value, num y, String? id) => [
        _t(label, r(16, y, _keyW - 32, 20), 20, color: 'ash', spacing: 2, lineHeight: 1.0),
        _t(value, r(16, y + 24, _keyW - 32, 30), 30, upperCase: true, id: id, lineHeight: 1.0, shrink: true, suffix: sfx(bind: 'temps.unit', size: 30, color: 'bone', space: true)),
      ];
  const allH = 12 + 4 * 54 + 3 * 8 + 12.0;
  return [
    control('temps', r(x, _trunkTop, _keyW, _touch), when: ['tempsHeat', 'tempsOne'], id: 'cockpit-temps', child: [
      shape('rrect', r(0, 0, _keyW, _touch), fill: 'inkLift', stroke: 'slate', strokeWidth: 1, radius: 14),
      ...part('temps.label', 'temps.text', 13, 'cockpit-temp'),
    ]),
    control('temps', r(x, _trunkTop, _keyW, allH), when: ['tempsHeat', 'tempsAll'], id: 'cockpit-temps', child: [
      shape('rrect', r(0, 0, _keyW, allH), fill: 'inkLift', stroke: 'slate', strokeWidth: 1, radius: 14),
      for (final (i, p) in const ['motor', 'controller', 'bms', 'pack'].indexed) ...part('temps.${p}Label', 'temps.$p', 12 + i * 62, 'cockpit-temp-$p'),
    ]),
  ];
}

Map<String, Object?> cockpitPack() {
  return packOver(
    'cockpit',
    blurb: 'Twin chevrons around a big speed',
    dash: {
      'elements': [
        ..._decor('accent'),
        ..._chevrons(left: 'hero.dial', right: 'power.fraction', fill: 'accent', fade: 0.18),
        _t('hero.unit', r(412, 86, 150, 28), 20, valign: 'center'),
        _t('power.word', r(718, 86, 150, 28), 20, align: 'right', valign: 'center'),
        ..._emblem('accent'),
        control('appsKey', r(_side, _keyTop, _keyW, _touch), style: _key),
        control('trunkKey', r(_side, _trunkTop, _keyW, _touch), style: _key),
        control('shortcutKey', r(1280 - _side - _shortcutW, _keyTop, _shortcutW, _touch), style: _key),
        ..._hero(),
        ..._nav(),
        ..._media(_slotTop, ['navIdle', 'mediaHasTrack']),
        ..._media(_slotTop + _navH + 8, ['navActive', 'mediaHasTrack']),
        control('trip', r(_side, _meterTop, _meterW, 64), style: {'flow': 'left'}, figure: [
          readout('trip.word', r(0, 0, 200, 24), size: 20, family: _f, weight: 700, color: 'ash', spacing: 2),
          _t('trip.value', r(0, 24, 200, 40), 30, id: 'cockpit-trip', suffix: sfx(bind: 'trip.unit', size: 30, color: 'bone', space: true), shrink: true),
        ], reset: [
          glyph('reset', r(0, 0, 28, 28), color: 'brand', id: 'cockpit-trip-reset'),
        ]),
        label('ODO', r(1280 - _side - 100, _meterTop, 100, 24), size: 20, family: _f, weight: 700, spacing: 2, align: 'right'),
        _t('ride.odo', r(1280 - _side - _meterW, _meterTop + 24, _meterW, 40), 30, align: 'right', id: 'cockpit-odo', suffix: sfx(bind: 'ride.unit', size: 30, color: 'bone', space: true), shrink: true),
        ..._battery('battery.soc', id: 'cockpit-soc'),
        control('modeBadge', r(540, _rowTop, 200, _rowH), child: [
          {...readout('mode.label', r(0, 0, 200, _rowH), size: 26, family: _f, weight: 700, spacing: 2.2, color: 'mode', align: 'center', valign: 'center', upperCase: true, id: 'cockpit-mode'), 'glow': 14},
        ]),
        _range('cockpit-range', caption: 'cockpit-range-caption'),
        ..._temps(),
        _t('hero.gear', r(600, 638, 80, 42), 32, align: 'center', id: 'cockpit-gear'),
        control('modePicker', r(440, 236, 400, 432), style: {'radius': 10, 'fontFamily': _f, 'fill': 'inkLift', 'foreground': 'bone', 'rowShape': 'slanted'}),
      ],
    },
    charging: [
      ..._decor('charging'),
      ..._chevrons(left: 'charging.level', right: 'charging.level', fill: 'charging', fade: 0.12, charging: true),
      ..._emblem('charging'),
      {...glyph('bolt', r(_cl + (_cw - 184) / 2, 248, 184, 184), color: 'charge', id: 'cockpit-charge-bolt'), 'glow': 12},
      control('chargeLimitKey', r(_navLeft, 444, _navW, _touch), style: {'fill': 'inkLift', 'border': 'slate', 'radius': 14}, child: [
        _t('charging.line', r(16, 0, _navW - 32, _touch), 28, align: 'center', valign: 'center', spacing: 0.8, upperCase: true, lines: 2, id: 'cockpit-charge-time'),
      ]),
      control('trunkKey', r(_side, _trunkTop, _keyW, _touch), style: _key),
      ..._battery('charging.soc', id: 'cockpit-charge-soc', tenth: 'charging.tenth'),
      _range('cockpit-charge-range'),
    ],
    lock: {
      'elements': [
        ..._emblem('brand', x: 0, y: 0, scale: 0.72),
        glyph('lock', r(76, 0, 22, 22), color: 'ash'),
        _t('lock.time', r(0, 38, 580, 156), 164, lineHeight: 0.92, shrink: true, id: 'lock-time'),
        readout('lock.date', r(0, 200, 580, 28), size: 22, family: _f, weight: 600, spacing: 2, color: 'ash', upperCase: true, id: 'lock-date'),
        _t('lock.value', r(0, 247, 140, 76), 56, id: 'lock-soc', suffix: sfx(text: '%', size: 24, keep: true)),
        _t('lock.range', r(172, 247, 400, 76), 56, id: 'lock-range', suffix: sfx(bind: 'lock.unitWord', size: 20, spacing: 1.4, gap: 8, id: 'lock-range-caption')),
        gauge('segments', 'lock.level', r(0, 332, 226, 8), count: 10, gap: 4, thickness: 8, lean: 0.48, track: 'slate', fill: 'bone', fillByLevel: true, roundUp: true, id: 'lock-battery-bar'),
        {...shape('rrect', r(0, 452, 400, 40), fill: 'charging', radius: 10, when: 'lockCharging'), 'opacity': 0.14},
        {...shape('rrect', r(0, 452, 400, 40), stroke: 'charging', strokeWidth: 1, radius: 10, when: 'lockCharging'), 'opacity': 0.55},
        glyph('bolt', r(14, 461, 22, 22), color: 'charging', follows: 'lock.charge', when: 'lockCharging'),
        readout('lock.charge', r(44, 452, 340, 40), size: 20, family: _f, weight: 700, spacing: 0.8, color: 'charging', valign: 'center', when: 'lockCharging', id: 'lock-charge-status'),
      ],
    },
  );
}
