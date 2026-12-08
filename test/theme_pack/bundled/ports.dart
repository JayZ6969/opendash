// The bundled packs. A pack whose code theme is still in the tree is built
// from it: the palettes, grounds and host choices are read from the theme
// itself, so they cannot drift. Once the code theme is deleted those are the
// pack's own, kept in its file; the layout is written here, in the theme's
// own coordinates, either way.
// `bundled_packs_test.dart` holds `assets/packs/` equal to this and
// rewrites it with --dart-define=WRITE_PACKS=true.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:opendash/themes/cockpit/cockpit_theme.dart';
import 'package:opendash/themes/engine/theme_api.dart';

import 'apex_port.dart';
import 'cockpit_port.dart';
import 'motion_port.dart';

/// Every bundled pack, in the registry's order.
const portIds = ['apex', 'pulse', 'ember', 'blades', 'ribbon', 'terrain', 'cockpit'];

/// The code themes still in the tree, by the id of the pack that ports them.
final Map<String, DashSkin> portedThemes = {
  'cockpit': const CockpitTheme(),
};

Map<String, Object?> portOf(String id) => switch (id) {
      'apex' => apexPack(),
      'cockpit' => cockpitPack(const CockpitTheme()),
      'pulse' || 'ember' || 'blades' || 'ribbon' || 'terrain' => motionPack(id, id),
      _ => throw ArgumentError(id),
    };

String encodePack(Map<String, Object?> pack) => '${const JsonEncoder.withIndent(' ').convert(pack)}\n';

// ------------------------------------------------------------ the frame

/// A pack whose code theme is gone: its own palettes, grounds, host
/// choices and credits as its file has them, the faces from the port.
Map<String, Object?> packOver(String id, {required Map<String, Object?> dash, List<Object?>? charging, Map<String, Object?>? lock, String? blurb, String? note, List<Map<String, String>>? thirdParty}) {
  final pack = (jsonDecode(File('assets/packs/$id.odtheme').readAsStringSync()) as Map<String, Object?>);
  if (blurb != null) pack['blurb'] = blurb;
  final credits = pack['credits']! as Map<String, Object?>;
  if (note != null) credits['note'] = note;
  if (thirdParty != null) credits['thirdParty'] = thirdParty;
  pack['dash'] = dash;
  charging == null ? pack.remove('charging') : pack['charging'] = charging;
  lock == null ? pack.remove('lock') : pack['lock'] = lock;
  return pack;
}

/// The parts of a pack every port reads from its theme.
Map<String, Object?> packFrom(DashSkin t,
    {required Map<String, Object?> dash, List<Object?>? charging, Map<String, Object?>? lock, String blurb = '', String? note, List<Map<String, String>> thirdParty = const [], Map<String, Object?> hostChanges = const {}}) {
  final tourMode = t.tour?.mode;
  final grounds = _grounds(t);
  return {
    'format': 1,
    'id': t.id,
    'version': 1,
    'name': t.name,
    if (blurb.isNotEmpty) 'blurb': blurb,
    'credits': {
      'author': t.credits!.author,
      'license': t.credits!.license,
      'note': ?(note ?? t.credits!.note),
      if (thirdParty.isNotEmpty) 'thirdParty': thirdParty,
    },
    'appearance': t.hasDay ? 'both' : 'dark',
    if (t.family case final f?) 'family': {'id': f.id, 'name': f.name, 'blurb': f.blurb},
    if (t.ownPicture) 'ownPicture': true,
    'palettes': [
      for (final p in t.palettes)
        {
          'id': p.id,
          'name': p.palette.name,
          'light': p.palette.isLight,
          'colors': _colours(p.palette),
          if (grounds.extras.isNotEmpty) 'extras': {for (final MapEntry(:key, :value) in grounds.extras.entries) key: _hex(value[p.id]!)},
        },
    ],
    'background': grounds.background,
    'host': {...hostJson(t.host), if (tourMode != null && tourMode != 'the badge') 'tourMode': tourMode, ...hostChanges},
    'dash': dash,
    'charging': ?charging,
    'lock': ?lock,
  };
}

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Map<String, String> _colours(DashPalette p) => {
      'ink': _hex(p.ink),
      'inkLift': _hex(p.inkLift),
      'bone': _hex(p.bone),
      'ash': _hex(p.ash),
      'slate': _hex(p.slate),
      'eco': _hex(p.eco),
      'normal': _hex(p.normal),
      'sport': _hex(p.sport),
      'hyper': _hex(p.hyper),
      'charging': _hex(p.charging),
      'parked': _hex(p.parked),
      'critical': _hex(p.critical),
      'warning': _hex(p.warning),
      if (p.brand case final b?) 'brand': _hex(b),
      if (p.diyColor case final d?) 'diy': _hex(d),
    };

final _alignNames = {
  Alignment.topLeft: 'topLeft',
  Alignment.topCenter: 'topCenter',
  Alignment.topRight: 'topRight',
  Alignment.centerLeft: 'centerLeft',
  Alignment.center: 'center',
  Alignment.centerRight: 'centerRight',
  Alignment.bottomLeft: 'bottomLeft',
  Alignment.bottomCenter: 'bottomCenter',
  Alignment.bottomRight: 'bottomRight',
};

/// The theme's ground on each side, by name: a colour of the palette where
/// it is one, a colour of the pack's own (`ground<n>`) where it is mixed.
({Map<String, Object?> background, Map<String, Map<String, Color>> extras}) _grounds(DashSkin t) {
  final specs = {for (final p in t.palettes) p.id: t.background(p.palette)};
  final extras = <String, Map<String, Color>>{};
  String? roleOf(DashPalette p, Color c) {
    for (final r in PaletteRole.values) {
      if (r == PaletteRole.critical || r == PaletteRole.warning) continue;
      if (r == PaletteRole.brand && p.brand == null) continue;
      if (r.of(p).toARGB32() == c.toARGB32()) return r.name;
    }
    return null;
  }

  List<Color> coloursOf(BackgroundSpec s) => switch (s) {
        SolidBackground(:final color) => [color],
        GradientBackground(:final colors) => colors,
        _ => throw StateError('a bundled pack has no picture'),
      };
  // A stop is a role only where it is the same role in every palette.
  final first = specs.values.first;
  final stops = coloursOf(first).length;
  final names = <String>[];
  for (var i = 0; i < stops; i++) {
    String? shared;
    var same = true;
    for (final p in t.palettes) {
      final cs = coloursOf(specs[p.id]!);
      final r = cs.length == stops ? roleOf(p.palette, cs[i]) : null;
      if (r == null || (shared != null && shared != r)) same = false;
      shared ??= r;
    }
    if (same && shared != null) {
      names.add(shared);
    } else {
      final name = 'ground$i';
      extras[name] = {for (final p in t.palettes) p.id: coloursOf(specs[p.id]!)[i]};
      names.add(name);
    }
  }
  Map<String, Object?> ground(BackgroundSpec s) => switch (s) {
        SolidBackground() => {'color': names.single},
        GradientBackground(:final stops, :final begin, :final end) => {
            'gradient': {
              'colors': names,
              'stops': ?stops,
              'begin': _alignNames[begin],
              'end': _alignNames[end],
            },
          },
        _ => throw StateError('a bundled pack has no picture'),
      };
  final dark = specs[t.defaultNight.id]!;
  final light = t.defaultDay == null ? null : specs[t.defaultDay!.id]!;
  for (final s in specs.values) {
    if (s.runtimeType != first.runtimeType || coloursOf(s).length != stops) throw StateError('${t.id}: grounds of different shapes');
  }
  return (background: light == null ? ground(dark) : {'dark': ground(dark), 'light': ground(light)}, extras: extras);
}

/// [h] as a pack's `host`. What a pack cannot say (where the lock's keys
/// stand) is left out and written down by the port.
Map<String, Object?> hostJson(HostChoices h) {
  final lock = h.lock;
  return {
    'statusStrip': h.statusStrip.name,
    'quickControls': h.quickControls.name,
    'appsEntry': [for (final e in AppsEntry.values) if (h.appsEntry.contains(e)) e.name],
    'telltales': h.telltales.name,
    'nav': h.nav.name,
    if (h.shade case final s?) 'shade': {'radius': s.radius, 'fontFamily': ?s.fontFamily, 'accent': ?s.accent?.name},
    if (h.settingsKey) 'settingsKey': true,
    'lock': {
      if (lock.layout != LockLayout.side) 'layout': lock.layout.name,
      'palette': ?lock.palette,
      'keyShape': lock.keyShape.name,
      'slantedSlots': lock.slantedSlots,
      'fontFamily': ?lock.fontFamily,
      'accent': ?lock.accent?.name,
      'buttonRadius': ?lock.buttonRadius,
      'filledButtons': lock.filledButtons,
      'upperCase': lock.upperCase,
      'emergencyHeight': lock.emergencyHeight,
      if (lock.faceLeft != 96) 'faceLeft': lock.faceLeft,
    },
    if (!h.settings.isCore)
      'settings': {
        'fontFamily': ?h.settings.fontFamily,
        'upperCase': h.settings.upperCase,
        'accent': h.settings.accent.name,
        'header': h.settings.header.name,
        'radius': ?h.settings.radius,
        'slanted': h.settings.slanted,
        'filled': h.settings.filled,
      },
    if (h.chrome.fontFamily != null || h.chrome.upperCase) 'chrome': {'fontFamily': ?h.chrome.fontFamily, 'upperCase': h.chrome.upperCase},
    if (h.volume.style == VolumeStyle.meter)
      'volume': {
        'at': [h.volume.at!.dx, h.volume.at!.dy],
        'fontFamily': ?h.volume.fontFamily,
        'accent': ?h.volume.accent?.name,
        'onCharging': h.volume.onCharging,
      },
    if (h.badge case final b?) 'badge': {'top': b.top, 'onCharging': b.onCharging},
    if (h.noticeAt case final n?) 'noticeAt': [n.dx, n.dy],
  };
}

// --------------------------------------------------------- the elements

List<num> r(num x, num y, num w, num h) => [x, y, w, h];

/// What flows after a value: a unit binding or a short fixed text.
Map<String, Object?> sfx({String? bind, String? text, required num size, String color = 'ash', int? weight, num? spacing, num? gap, bool keep = false, bool space = false, String? id}) => {
      'id': ?id,
      'bind': ?bind,
      'text': ?text,
      'size': size,
      'color': color,
      'weight': ?weight,
      if (spacing != null && spacing != 0) 'spacing': spacing,
      if (gap != null && gap != 0) 'gap': gap,
      if (keep) 'keep': true,
      if (space) 'space': true,
    };

/// [when]: one condition, or a list that must all hold.
Map<String, Object?> readout(String bind, List<num> rect,
        {required num size,
        String family = 'Archivo',
        int weight = 500,
        String color = 'bone',
        String align = 'left',
        String? valign,
        num? spacing,
        num? lineHeight = 1.0,
        bool upperCase = false,
        Object? when,
        Object? suffix,
        int? lines,
        bool shrink = false,
        String? id,
        String? colorParked,
        bool? tabular}) =>
    {
      'kind': 'readout',
      'id': ?id,
      'bind': bind,
      'rect': rect,
      'size': size,
      'family': family,
      'weight': weight,
      'color': color,
      'align': align,
      'valign': ?valign,
      if (spacing != null && spacing != 0) 'spacing': spacing,
      'lineHeight': ?lineHeight,
      if (upperCase) 'upperCase': true,
      'tabular': ?tabular,
      'suffix': ?suffix,
      'lines': ?lines,
      if (shrink) 'shrink': true,
      'colorParked': ?colorParked,
      'when': ?when,
    };

Map<String, Object?> label(String text, List<num> rect,
        {required num size, String family = 'Archivo', int weight = 500, String color = 'ash', String align = 'left', String? valign, num? spacing, num? lineHeight = 1.0, Object? when, Object? suffix, String? id}) =>
    {
      'kind': 'label',
      'id': ?id,
      'text': text,
      'rect': rect,
      'size': size,
      'family': family,
      'weight': weight,
      'color': color,
      'align': align,
      'valign': ?valign,
      if (spacing != null && spacing != 0) 'spacing': spacing,
      'lineHeight': ?lineHeight,
      'suffix': ?suffix,
      'when': ?when,
    };

/// Elements that belong together, their rects relative to [rect].
Map<String, Object?> together(List<num> rect, List<Object?> children, {Object? when, String? id}) =>
    {'kind': 'group', 'id': ?id, 'rect': rect, 'when': ?when, 'children': children};

Map<String, Object?> glyph(String name, List<num> rect, {required String color, String? follows, Object? when, String? id}) =>
    {'kind': 'glyph', 'id': ?id, 'name': name, 'rect': rect, 'color': color, 'follows': ?follows, 'when': ?when};

Map<String, Object?> block(String name, List<num> rect, {String family = 'Archivo', bool slanted = false, String? accent, Object? when, String? id}) =>
    {'kind': 'block', 'id': ?id, 'name': name, 'rect': rect, 'family': family, if (slanted) 'slanted': true, 'accent': ?accent, 'when': ?when};

Map<String, Object?> shape(String shape, List<num> rect, {String? fill, String? stroke, num? strokeWidth, num? radius, List<List<num>>? points, String? edge, Object? when, String? id}) => {
      'kind': 'shape',
      'id': ?id,
      'shape': shape,
      'rect': rect,
      'fill': ?fill,
      'stroke': ?stroke,
      'strokeWidth': ?strokeWidth,
      'radius': ?radius,
      'points': ?points,
      'edge': ?edge,
      'when': ?when,
    };

/// A parallelogram leaning right in [rect], its top edge set in by [lean]
/// of its height, as Apex's slant.
Map<String, Object?> slant(List<num> rect, {required String fill, double lean = 0.29, num radius = 6, Object? when, String? id}) {
  final w = rect[2].toDouble(), h = rect[3].toDouble();
  final l = (h * lean).clamp(0.0, w * 0.45);
  return shape('poly', rect, fill: fill, when: when, id: id, radius: radius, points: [
    [l, 0],
    [w, 0],
    [w - l, h],
    [0, h],
  ]);
}

Map<String, Object?> gauge(String kind, String bind, List<num> rect,
        {String? track,
        String? fill,
        bool fillByLevel = false,
        num? thickness,
        num? start,
        num? sweep,
        String? axis,
        int? count,
        num? gap,
        num? lean,
        List<List<num>>? points,
        List<(num, String)> zones = const [],
        bool roundUp = false,
        num? radius,
        String? regenFill,
        Object? when,
        String? id,
        String? entrance}) =>
    {
      'kind': kind,
      'id': ?id,
      'bind': bind,
      'rect': rect,
      'track': ?track,
      'fill': ?fill,
      if (fillByLevel) 'fillByLevel': true,
      'thickness': ?thickness,
      'start': ?start,
      'sweep': ?sweep,
      'axis': ?axis,
      'count': ?count,
      'gap': ?gap,
      'lean': ?lean,
      if (roundUp) 'roundUp': true,
      'radius': ?radius,
      'regenFill': ?regenFill,
      'points': ?points,
      if (zones.isNotEmpty) 'zones': [for (final (from, fill) in zones) {'from': from, 'fill': fill}],
      'when': ?when,
      'entrance': ?entrance,
    };

Map<String, Object?> control(String name, List<num> rect,
        {Map<String, Object?>? style,
        List<Object?>? child,
        List<Object?>? childOpen,
        List<Object?>? figure,
        List<Object?>? reset,
        Object? when,
        String? id}) =>
    {
      'kind': 'control',
      'id': ?id,
      'name': name,
      'rect': rect,
      'style': ?style,
      'child': ?child,
      'childOpen': ?childOpen,
      'figure': ?figure,
      'reset': ?reset,
      'when': ?when,
    };
