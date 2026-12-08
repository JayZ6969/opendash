// Cockpit (lib/themes/cockpit/) as pack elements, in CockpitLayout's
// coordinates. The chevrons are path gauges along their middles; their
// ticks, numerals, mesh and glow are the painter's and have no element.
import 'package:opendash/themes/cockpit/cockpit_theme.dart';

import 'ports.dart';

const _f = 'Chakra Petch';
const _s = CockpitLayout.side;

const _key = {'fill': 'inkLift', 'border': 'slate', 'foreground': 'bone', 'radius': 14, 'fontFamily': _f, 'labelSize': 22};

/// The two chevrons: from their foot to their head, along the middle of
/// the painter's outer and inner edges.
List<Object?> _chevrons(String left, String right, {String fill = 'accent'}) => [
      gauge('path', left, r(240, 120, 205, 530), points: [[205, 530], [47.5, 264], [205, 0]], thickness: 36, track: 'slate', fill: fill, entrance: 'sweep'),
      gauge('path', right, r(835, 120, 206, 530), points: [[0, 530], [157.5, 264], [0, 0]], thickness: 36, track: 'slate', fill: fill, entrance: 'sweep'),
    ];

List<Object?> _battery(String socBind) => [
      gauge('segments', 'battery.level', r(_s, CockpitLayout.rowTop + 28, 200, 24), count: 10, gap: 4, thickness: 24, track: 'slate', fill: 'bone', fillByLevel: true),
      readout(socBind, r(_s + 216, CockpitLayout.rowTop, 140, CockpitLayout.rowHeight), size: 36, family: _f, weight: 700, lineHeight: null),
    ];

List<Object?> _range() => [
      readout('range.value', r(920, CockpitLayout.rowTop, 110, CockpitLayout.rowHeight), size: 36, family: _f, weight: 700, align: 'right', lineHeight: null),
      readout('range.unit', r(1036, CockpitLayout.rowTop, 44, CockpitLayout.rowHeight), size: 22, family: _f, weight: 700, color: 'ash', lineHeight: null),
      readout('range.word', r(1084, CockpitLayout.rowTop, 164, CockpitLayout.rowHeight), size: 22, family: _f, weight: 700, spacing: 1.2, color: 'ash', upperCase: true, lineHeight: null),
    ];

Map<String, Object?> cockpitPack(CockpitTheme t) {
  const cl = CockpitLayout.centerLeft, cw = CockpitLayout.centerWidth;
  const meter = CockpitLayout.meterTop, mw = CockpitLayout.meterWidth;
  // Cockpit raises the speed while a route or a track shows; a pack's
  // elements keep their place, so the turn and the track sit under the
  // centred speed, and the mode word comes up 16 px clear of the media.
  const navTop = 460.0, navH = 88.0, mediaTop = navTop + navH + 4;
  const badgeTop = 664.0;
  return packFrom(
    t,
    blurb: 'Twin chevrons around a big speed',
    dash: {
      'elements': [
        ..._chevrons('hero.dial', 'power.fraction'),
        control('appsKey', r(_s, CockpitLayout.keyTop, CockpitLayout.keyWidth, CockpitLayout.touch), style: _key),
        control('trunkKey', r(_s, CockpitLayout.trunkTop, CockpitLayout.keyWidth, CockpitLayout.touch), style: _key),
        control('shortcutKey', r(1280 - _s - CockpitLayout.shortcutWidth, CockpitLayout.keyTop, CockpitLayout.shortcutWidth, CockpitLayout.touch), style: _key),
        readout('hero.text', r(cl, CockpitLayout.speedCenteredTop, cw, 134), size: 152, family: _f, weight: 700, spacing: -2, lineHeight: 0.88, align: 'center'),
        readout('hero.unit', r(cl, CockpitLayout.wordCenteredTop, cw, 26), size: 22, family: _f, weight: 700, spacing: 1.4, color: 'ash', align: 'center'),
        shape('rrect', r(CockpitLayout.navLeft, navTop, CockpitLayout.navWidth, navH), fill: 'inkLift', stroke: 'slate', strokeWidth: 2, radius: 14, when: 'navActive'),
        control('turnArrow', r(CockpitLayout.navLeft + 14, navTop + (navH - 56) / 2, 56, 56), style: {'foreground': 'brand'}, when: 'navActive'),
        readout('nav.distance', r(CockpitLayout.navLeft + 82, navTop + 10, 150, 36), size: 32, family: _f, weight: 700, color: 'brand', when: 'navActive'),
        readout('nav.total', r(CockpitLayout.navLeft + 236, navTop + 16, 120, 24), size: 20, family: _f, weight: 700, color: 'ash', when: 'navActive'),
        readout('nav.instruction', r(CockpitLayout.navLeft + 82, navTop + 52, 274, 26), size: 22, family: _f, weight: 700, when: 'navActive'),
        control('navClose', r(CockpitLayout.navLeft + CockpitLayout.navWidth - 84, navTop + 2, 80, navH - 4), style: {'foreground': 'ash'}, when: 'navActive'),
        readout('media.title', r(cl + 5, mediaTop, 380, 26), size: 22, family: _f, weight: 700, align: 'center', when: 'mediaHasTrack'),
        control('mediaTransport', r(512, mediaTop + 30, 256, 80), when: 'mediaHasTrack', style: {
          'fill': 'inkLift',
          'border': 'slate',
          'foreground': 'bone',
          'radius': 14,
          'primary': {'fill': 'brand', 'foreground': 'ink', 'radius': 14},
        }),
        control('trip', r(_s, meter, mw, 64), figure: [
          label('TRIP', r(0, 0, 100, 24), size: 20, family: _f, weight: 700, spacing: 2),
          readout('trip.value', r(0, 26, 170, 38), size: 30, family: _f, weight: 700),
          readout('trip.unit', r(176, 26, 60, 38), size: 30, family: _f, weight: 700),
        ]),
        label('ODO', r(1280 - _s - 100, meter, 100, 24), size: 20, family: _f, weight: 700, spacing: 2, align: 'right'),
        readout('ride.odo', r(1280 - _s - mw, meter + 26, mw - 66, 38), size: 30, family: _f, weight: 700, align: 'right'),
        readout('ride.unit', r(1280 - _s - 60, meter + 26, 60, 38), size: 30, family: _f, weight: 700, align: 'right'),
        ..._battery('battery.soc'),
        control('modeBadge', r(540, badgeTop, 200, 80), child: [
          readout('mode.label', r(0, 24, 200, 32), size: 26, family: _f, weight: 700, spacing: 2.2, color: 'mode', align: 'center', upperCase: true),
        ]),
        ..._range(),
        control('modePicker', r(440, 236, 400, 432), style: {'radius': 10, 'fontFamily': _f, 'fill': 'inkLift', 'foreground': 'bone', 'rowShape': 'slanted'}),
      ],
    },
    charging: [
      ..._chevrons('charging.level', 'charging.level', fill: 'charging'),
      control('trunkKey', r(_s, CockpitLayout.trunkTop, CockpitLayout.keyWidth, CockpitLayout.touch), style: _key),
      // Cockpit's bolt is an icon; a pack has the charge itself there.
      readout('charging.soc', r(cl, CockpitLayout.speedCenteredTop - 42, cw, 184), size: 160, family: _f, weight: 700, lineHeight: 0.88, align: 'center', color: 'charging'),
      readout('charging.status', r(CockpitLayout.navLeft + 20, 204, CockpitLayout.navWidth - 40, 26), size: 22, family: _f, weight: 700, color: 'charging', align: 'center'),
      control('chargeLimitKey', r(CockpitLayout.navLeft, CockpitLayout.wordCenteredTop + 16, CockpitLayout.navWidth, 80), style: {'fill': 'inkLift', 'border': 'slate', 'radius': 14}, child: [
        label('LIMIT', r(20, 24, 100, 32), size: 28, family: _f, weight: 700, spacing: 0.8, color: 'bone'),
        readout('charging.limit', r(130, 24, 120, 32), size: 28, family: _f, weight: 700),
      ]),
      ..._battery('charging.soc'),
      ..._range(),
    ],
    lock: {
      'elements': [
        readout('lock.time', r(0, 44, 580, 156), size: 124, family: _f, weight: 700, lineHeight: 0.92),
        readout('lock.date', r(0, 206, 580, 28), size: 22, family: _f, weight: 700, spacing: 2, color: 'ash', upperCase: true),
        readout('lock.soc', r(0, 256, 150, 70), size: 56, family: _f, weight: 700),
        readout('lock.range', r(182, 256, 140, 70), size: 56, family: _f, weight: 700),
        readout('lock.unit', r(330, 280, 50, 30), size: 20, family: _f, weight: 700, spacing: 1.4, color: 'ash'),
        label('RANGE', r(384, 280, 100, 30), size: 20, family: _f, weight: 700, spacing: 1.4),
        gauge('segments', 'lock.level', r(0, 338, 300, 24), count: 10, gap: 4, thickness: 24, track: 'slate', fill: 'bone', fillByLevel: true),
        // Clear of core's handlebar note (y 552 on the screen).
        readout('lock.charge', r(14, 420, 560, 30), size: 20, family: _f, weight: 700, spacing: 0.8, color: 'charging'),
      ],
    },
  );
}
