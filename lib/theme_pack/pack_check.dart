import 'package:flutter/painting.dart';

import 'core_data.dart';
import 'pack_bindings.dart';
import 'pack_format.dart';
import 'pack_scenes.dart';

typedef MeasureText = Size Function(String text, {required String family, required double size, required int weight, required bool tabular});

/// One line of [text] as the bundled face draws it.
Size painterMeasure(String text, {required String family, required double size, required int weight, required bool tabular}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        fontFeatures: [if (tabular) const FontFeature.tabularFigures()],
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final s = painter.size;
  painter.dispose();
  return s;
}

/// Empty when the pack may be ridden with. Pure: no I/O, no provider.
/// [pictures] are the pack's assets as OpenDash decoded them.
List<PackRefusal> checkPack(Pack pack, {Map<String, PackPicture> pictures = const {}, MeasureText measure = painterMeasure}) {
  final c = _Check(pack, measure);
  c.run();
  return c.result();
}

/// An element where it lands on its face, with what holds it.
class _Placed {
  _Placed(this.e, this.rect, this.whens, this.container, {required this.inPages});
  final PackElement e;
  final Rect rect;
  final List<PackWhen> whens;

  /// Elements are held apart only from others in the same container.
  final String container;
  final bool inPages;

  bool get solid => e is PackReadout || e is PackLabel || e is PackGauge || e is PackControl || e is PackPages;
  /// What core's layers may not lie over; a control answers for what it holds.
  bool get coreCovers => !container.contains('(control ') && (e is PackReadout || e is PackLabel || e is PackGauge || e is PackControl);
  bool shows(PackScene s) => whens.every(s.shows);
}

class _Check {
  _Check(this.pack, this.measure);
  final Pack pack;
  final MeasureText measure;
  final out = <PackRefusal>[];

  void refuse(PackRule rule, String where, String message, {PackScene? scene}) => out.add(PackRefusal(rule, where, message, scene: scene));

  /// One refusal per mistake, in the first scene it shows.
  List<PackRefusal> result() {
    final seen = <String>{};
    return [
      for (final r in out)
        if (seen.add('${r.rule.name}|${r.where}|${r.message}|${r.palette}')) r,
    ];
  }

  void run() {
    for (final problem in pack.host.validate()) {
      refuse(PackRule.badValue, 'host', 'Core cannot draw this: $problem.');
    }
    if (pack.dash case PackElements(:final elements)) {
      _face(elements, PackFace.dash, PackCore.canvas, 'dash');
    }
    if (pack.charging case final charging?) {
      _face(charging, PackFace.charging, PackCore.chargingCanvas.size, 'charging');
    }
    if (pack.lock case final lock?) {
      _face(lock.elements, PackFace.lock, PackCore.lockFace.size, 'lock');
    }
  }

  List<_Placed> _place(List<PackElement> list, Offset at, List<PackWhen> whens, String container, Rect room, {required bool inPages}) {
    final placed = <_Placed>[];
    for (final e in list) {
      final rect = e.rect.shift(at);
      if (!room.inflate(0.5).contains(rect.topLeft) || !room.inflate(0.5).contains(rect.bottomRight)) {
        refuse(PackRule.offCanvas, e.path, 'Reaches past ${container.isEmpty ? 'the face' : 'what holds it'}: $rect is not inside $room.');
      }
      final w = [...whens, ?e.when];
      placed.add(_Placed(e, rect, w, container, inPages: inPages));
      switch (e) {
        case PackControl():
          for (final (key, inner) in [('child', e.child), ('childOpen', e.childOpen), ('figure', e.figure), ('reset', e.reset)]) {
            placed.addAll(_place(inner, rect.topLeft, w, '${e.path}.$key', rect, inPages: inPages));
          }
        case PackPages():
          // Core draws the dots in a row of touch cells at the foot.
          final pageRoom = Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom - PackCore.touchMin);
          for (final (i, page) in e.pages.indexed) {
            placed.addAll(_place(page, rect.topLeft, w, '${e.path}[$i]', pageRoom, inPages: true));
          }
        default:
      }
    }
    return placed;
  }

  void _face(List<PackElement> elements, PackFace face, Size room, String name) {
    final placed = _place(elements, Offset.zero, const [], '', Offset.zero & room, inPages: false);
    final arts = [for (final (i, e) in elements.indexed) if (e is PackArt) (i, e)];
    for (final (_, extra) in arts.skip(1)) {
      refuse(PackRule.cap, extra.path, 'At most one art on a face.');
    }
    for (final (i, art) in arts.take(1)) {
      if (i != 0) refuse(PackRule.cap, art.path, 'Art lies under everything: it is the first element of its face.');
      if ((art.rect.left).abs() > 0.5 || (art.rect.top).abs() > 0.5 || (art.rect.width - room.width).abs() > 0.5 || (art.rect.height - room.height).abs() > 0.5) {
        refuse(PackRule.cap, art.path, 'Art fills its whole face.');
      }
    }
    for (final p in placed) {
      _text(p);
      _touch(p);
    }
    final scenes = [for (final s in PackScene.values) if (s.face == face) s];
    for (final scene in scenes) {
      final present = [for (final p in placed) if (p.shows(scene)) p];
      final shown = [for (final p in present) if (!_faded(p, scene)) p];
      _underCore(shown, scene);
      _overlaps(shown, scene);
      for (final p in shown) {
        if (_drawnSize(p.e) case final size? when size >= PackCore.textFloor) _movingFloor(p, scene);
      }
      if (face == PackFace.dash) _mustHaves(present, scene, name);
    }
    if (face == PackFace.dash) {
      final reach = PackCore.alertReach(stripAtBottom: pack.host.statusStrip == 'bottom');
      for (final p in placed) {
        if (_isMustHave(p) && p.rect.deflate(0.5).overlaps(reach)) {
          refuse(PackRule.mustHave, p.e.path, 'Lies where core\'s banner and call bar reach ($reach), which fades it: a must-have stays in view.');
        }
      }
    }
  }

  /// While a banner or the call bar is up, what lies in its reach is faded out.
  bool _faded(_Placed p, PackScene s) =>
      (s.alert || s.call) && p.rect.deflate(0.5).overlaps(PackCore.alertReach(stripAtBottom: pack.host.statusStrip == 'bottom'));

  void _underCore(List<_Placed> shown, PackScene scene) {
    final layers = scene.face == PackFace.lock
        ? const <CoreLayer>[]
        : PackCore.standing(
            stripAtBottom: pack.host.statusStrip == 'bottom',
            telltales: pack.host.telltales,
            quickControls: pack.host.quickControls,
            nav: pack.host.nav,
            appsEntry: pack.host.appsEntry,
            scene: scene,
          );
    for (final p in shown) {
      if (!p.coreCovers) continue;
      for (final l in layers) {
        if (p.rect.deflate(1.5).overlaps(l.rect)) {
          refuse(PackRule.underCore, p.e.path, 'Lies under core\'s ${l.name} (${l.rect}).', scene: scene);
        }
      }
    }
  }

  void _overlaps(List<_Placed> shown, PackScene scene) {
    final solid = [for (final p in shown) if (p.solid) p];
    for (var i = 0; i < solid.length; i++) {
      for (var j = i + 1; j < solid.length; j++) {
        final a = solid[i], b = solid[j];
        if (a.container != b.container) continue;
        if (_otherModes(a, b)) continue;
        if (_inHole(a, b) || _inHole(b, a)) continue;
        if (a.rect.deflate(0.5).overlaps(b.rect.deflate(0.5))) {
          refuse(PackRule.overlap, b.e.path, 'Lies over ${a.e.path}.', scene: scene);
        }
      }
    }
  }

  static bool _otherModes(_Placed a, _Placed b) {
    final ma = {for (final w in a.whens) if (w.mode != null) w.mode}, mb = {for (final w in b.whens) if (w.mode != null) w.mode};
    return ma.isNotEmpty && mb.isNotEmpty && ma.intersection(mb).isEmpty;
  }

  /// A readout inside a dial's opening is not on its ring.
  static bool _inHole(_Placed ring, _Placed other) {
    final g = ring.e;
    if (g is! PackGauge || g.kind != 'arc') return false;
    final hole = ring.rect.deflate(g.thickness);
    return hole.contains(other.rect.topLeft) && hole.contains(other.rect.bottomRight);
  }

  (String text, String family, double size, int weight, bool tabular, bool free)? _drawn(PackElement e) => switch (e) {
        PackReadout(:final bind, :final family, :final size, :final weight, :final tabular) => (
            packBindings[bind]!.widest ?? 'Ag',
            family,
            size,
            weight,
            tabular,
            packBindings[bind]!.widest == null,
          ),
        PackLabel(:final text, :final family, :final size, :final weight) => (text, family, size, weight, false, false),
        _ => null,
      };

  void _text(_Placed p) {
    final e = p.e;
    if (e is PackControl && (e.style['labelSize'] as double? ?? PackCore.textFloor) < PackCore.textFloor) {
      final s = e.style['labelSize']! as double;
      refuse(PackRule.textFloor, e.path, 'A label of ${s.toStringAsFixed(0)} px; text is at least ${PackCore.textFloor.toStringAsFixed(0)}.');
    }
    final d = _drawn(e);
    if (d == null) return;
    final (text, family, size, weight, tabular, free) = d;
    if (size < PackCore.textFloor) {
      refuse(PackRule.textFloor, e.path, 'Text of ${size.toStringAsFixed(0)} px; text is at least ${PackCore.textFloor.toStringAsFixed(0)} anywhere.');
      return;
    }
    final s = measure(text, family: family, size: size, weight: weight, tabular: tabular);
    if (s.height > p.rect.height + 0.5 || (!free && s.width > p.rect.width + 0.5)) {
      refuse(PackRule.textFit, e.path,
          '"$text" at ${size.toStringAsFixed(0)} px takes ${s.width.ceil()}x${s.height.ceil()}; the rect is ${p.rect.width.floor()}x${p.rect.height.floor()}.');
    }
  }

  static double? _drawnSize(PackElement e) => switch (e) {
        PackReadout(:final size) || PackLabel(:final size) => size,
        _ => null,
      };

  void _movingFloor(_Placed p, PackScene scene) {
    if (!scene.moving) return;
    final e = p.e;
    final (double size, bool figure)? d = switch (e) {
      PackReadout(:final bind, :final size) => (size, packBindings[bind]!.figure),
      PackLabel(:final size) => (size, false),
      _ => null,
    };
    if (d == null) return;
    final floor = d.$2 ? PackCore.ridingValue : PackCore.ridingLabel;
    if (d.$1 < floor) {
      refuse(PackRule.textFloor, e.path, 'Shown on the move at ${d.$1.toStringAsFixed(0)} px; a ${d.$2 ? 'figure' : 'word'} there is at least ${floor.toStringAsFixed(0)}.',
          scene: scene);
    }
  }

  void _touch(_Placed p) {
    final e = p.e;
    if (e is! PackControl) return;
    final floor = PackCore.controlFloors[e.name]!;
    void hold(Rect r, String what) {
      if (r.width + 0.5 < floor.width || r.height + 0.5 < floor.height) {
        refuse(PackRule.touchFloor, e.path,
            '$what is ${r.width.floor()}x${r.height.floor()}; a ${e.name} takes a touch in at least ${floor.width.toStringAsFixed(0)}x${floor.height.toStringAsFixed(0)}.');
      }
    }

    hold(p.rect, 'The control');
    if (e.name == 'trip') {
      for (final (part, list) in [('The figure', e.figure), ('The reset', e.reset)]) {
        if (list.isEmpty) continue;
        hold(list.map((x) => x.rect).reduce((a, b) => a.expandToInclude(b)), part);
      }
    }
  }

  static bool _isMustHave(_Placed p) => switch (p.e) {
        PackReadout(:final bind) => const {'hero.text', 'hero.unit', 'mode.label', 'battery.soc'}.contains(bind),
        PackControl(:final name) => name == 'modeBadge',
        _ => false,
      };

  void _mustHaves(List<_Placed> shown, PackScene scene, String face) {
    final top = [for (final p in shown) if (!p.inPages) p];
    bool has(String bind, {double min = 0}) => top.any((p) => p.e is PackReadout && (p.e as PackReadout).bind == bind && (p.e as PackReadout).size >= min);
    final missing = [
      if (!has('hero.text', min: PackCore.ridingValue)) 'the speed (hero.text, at ${PackCore.ridingValue.toStringAsFixed(0)} px or more)',
      if (!has('hero.unit')) 'its unit (hero.unit)',
      if (!has('mode.label') && !top.any((p) => p.e is PackControl && (p.e as PackControl).name == 'modeBadge')) 'the mode (mode.label or a modeBadge)',
      if (!has('battery.soc')) 'the battery (battery.soc)',
    ];
    if (missing.isNotEmpty) {
      refuse(PackRule.mustHave, face, 'Not shown here, outside pages: ${missing.join(', ')}.', scene: scene);
    }
  }
}
