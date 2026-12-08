import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/theme_api.dart';
import 'pack_theme.dart';

/// The widget key of an element a pack placed: `pack-` and where it is in
/// the file (`pack-dash.elements[3]`). Conformance lists these.
String packElementKey(PackElement e) {
  final cut = e.path.indexOf(' (');
  var at = cut < 0 ? e.path : e.path.substring(0, cut);
  // A nested element's path names each holder: keep only the indices.
  at = at.replaceAll(RegExp(r' \([^)]*\)'), '');
  return 'pack-$at';
}

/// The colours an element is drawn in now: the live palette, the accent the
/// dash wears, and the mode's own colour.
class _Look {
  _Look(this.theme, this.p, this.accent, this.mode);
  final PackTheme theme;
  final DashPalette p;
  final Color accent;
  final ModeView? mode;

  Color of(String name) => switch (name) {
        'accent' => accent,
        'mode' => mode?.colorIn(p) ?? accent,
        'brand' => p.brand ?? accent,
        'diy' => p.diy,
        _ => PaletteRole.values.asNameMap()[name]?.of(p, live: accent) ?? theme.extraIn(p, name) ?? p.bone,
      };

  /// [own], unless core's state for the reading says otherwise.
  Color reading(Reading r, Color own, {required bool stateColoured}) {
    if (!stateColoured) return own;
    return switch (r.level) {
      Level.critical => p.critical,
      Level.warning => p.warning,
      Level.normal => r.dim ? p.ash : own,
    };
  }
}

/// What an element is drawn inside: the face, and what a wrapping control
/// handed down.
class _Scope {
  const _Scope({required this.face, this.trip, this.temps, this.badge, this.offset = Offset.zero});
  final PackFace face;
  final TripView? trip;
  final TempsView? temps;
  final ModeView? badge;

  /// Where the holder lies on the face: rects inside a control or pages are
  /// relative to it.
  final Offset offset;

  _Scope inside(Offset at, {TripView? trip, TempsView? temps, ModeView? badge}) => _Scope(
        face: face,
        trip: trip ?? this.trip,
        temps: temps ?? this.temps,
        badge: badge ?? this.badge,
        offset: offset + at,
      );
}

/// Draws one face of a layout pack from its element list, in order, each in
/// its rect. Everything shown is read through the kit, so each readout keeps
/// its own rebuild and core's rules; the pack only places and colours.
class PackFaceView extends StatelessWidget {
  const PackFaceView({super.key, required this.theme, required this.elements, required this.face, this.kit, this.lock, this.slot = false});
  final PackTheme theme;
  final List<PackElement> elements;
  final PackFace face;
  final ClusterKit? kit;
  final LockKit? lock;

  /// A slot of the status strip: below the banner's reach, never faded.
  final bool slot;

  @override
  Widget build(BuildContext context) {
    final i = _Interpreter(theme, kit, lock, face, elements, slot: slot);
    return Stack(clipBehavior: Clip.none, children: [for (final e in elements) i.placed(e, _Scope(face: face))]);
  }
}

class _Interpreter {
  _Interpreter(this.theme, this.kit, this.lock, this.face, this.elements, {this.slot = false});
  final bool slot;
  final PackTheme theme;
  final ClusterKit? kit;
  final LockKit? lock;
  final PackFace face;
  final List<PackElement> elements;

  static const _alertFade = Duration(milliseconds: 150);
  static const _gaugeEase = Duration(milliseconds: 180);

  bool get _dash => face == PackFace.dash;

  /// The colours now, rebuilt with the palette and the accent.
  Widget look(Widget Function(_Look) build, {bool mode = false, ModeView? badge}) {
    final k = kit;
    if (k == null) {
      final p = lock!.palette;
      return build(_Look(theme, p, p.parked, null));
    }
    if (mode && badge == null) return k.look((context, p, accent) => k.mode((context, m) => build(_Look(theme, p, accent, m))));
    return k.look((context, p, accent) => build(_Look(theme, p, accent, badge)));
  }

  static bool _usesMode(List<String?> colours) => colours.contains('mode');

  /// [e] in its rect, shown when its `when` holds, faded under an alert,
  /// with its entrance and the scrim the check found under it.
  Widget placed(PackElement e, _Scope s) {
    final rect = e.rect;
    if (e is PackArt) return Positioned.fill(child: art(e));
    Widget child = SizedBox.fromSize(key: _keyed(e) ? ValueKey(packElementKey(e)) : null, size: rect.size, child: draw(e, s));
    child = _entrance(e, child);
    final scrim = theme.scrims[e.path] ?? 0;
    if (scrim > 0 && _scrimShows(e, s)) {
      child = Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: -8,
          top: -8,
          right: -8,
          bottom: -8,
          child: IgnorePointer(
            child: look((l) => ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ColoredBox(key: ValueKey('scrim-${packElementKey(e)}'), color: l.p.ink.withValues(alpha: scrim.clamp(0.0, 1.0))),
                )),
          ),
        ),
        child,
      ]);
    }
    child = _when(e, child);
    final absolute = rect.shift(s.offset);
    // The charging face too: core's banner comes down over it as over the dash.
    if (face != PackFace.lock && !slot && s.offset == Offset.zero && absolute.deflate(0.5).overlaps(PackCore.alertReach(stripAtBottom: theme.host.statusStrip == StripEdge.bottom))) {
      final inner = child;
      child = kit!.alertShift((context, shift) => AnimatedOpacity(opacity: shift > 0 ? 0 : 1, duration: _alertFade, child: inner));
    }
    return Positioned.fromRect(rect: rect, child: child);
  }

  static bool _keyed(PackElement e) => e is PackReadout || e is PackLabel || e is PackGauge;

  /// A scrim found over a picture is drawn where a picture is: over a
  /// picture ground, or over a picture element listed before it.
  bool _scrimShows(PackElement e, _Scope s) {
    if (face == PackFace.lock || kit?.ground is ImageBackground) return true;
    final at = e.rect.shift(s.offset);
    for (final below in elements) {
      if (identical(below, e)) break;
      if (below is PackImageElement && below.rect.overlaps(at)) return true;
    }
    return false;
  }

  Widget _entrance(PackElement e, Widget child) {
    final k = kit;
    if (k == null || e.entrance == 'none' || !_dash) return child;
    if (e.entrance == 'sweep' && e is PackGauge) return child;
    return k.entrance((context, t) => t >= 1 ? child : Opacity(opacity: t.clamp(0.0, 1.0), child: child));
  }

  Widget _when(PackElement e, Widget child) {
    final w = e.when;
    if (w == null) return child;
    if (!_dash) return w.kind == 'charging' && face == PackFace.charging ? child : const SizedBox.shrink();
    final k = kit!;
    return switch (w.kind) {
      'parked' => k.moving((context, moving) => moving ? const SizedBox.shrink() : child),
      'riding' => k.moving((context, moving) => moving ? child : const SizedBox.shrink()),
      'navActive' => k.nav((context, n) => n.active ? child : const SizedBox.shrink()),
      'navIdle' => k.nav((context, n) => n.active ? const SizedBox.shrink() : child),
      'mediaHasTrack' => k.media((context, m) => m.hasTrack ? child : const SizedBox.shrink()),
      'mode' => k.mode((context, m) => _inMode(m, w.mode!) ? child : const SizedBox.shrink()),
      _ => const SizedBox.shrink(),
    };
  }

  /// A mode's element shows only while that mode drives: never parked, in
  /// reverse or on the charger.
  static bool _inMode(ModeView m, String mode) => switch (m.kind) {
        ModeKind.drive => m.mode?.label == mode,
        ModeKind.custom => mode == 'DIY',
        _ => false,
      };

  Widget draw(PackElement e, _Scope s) => switch (e) {
        PackReadout() => readout(e, s),
        PackLabel() => label(e, s),
        PackGauge() => gauge(e, s),
        PackShape() => shape(e, s),
        PackImageElement() => image(e),
        PackControl() => control(e, s),
        PackPages() => pages(e, s),
        PackArt() => const SizedBox.shrink(),
      };

  // ------------------------------------------------------------ readouts

  /// What [binding] reads now, rebuilt on its own view only.
  Widget reading(String binding, _Scope s, Widget Function(Reading) build) {
    final dot = binding.indexOf('.');
    final view = dot < 0 ? binding : binding.substring(0, dot);
    final field = dot < 0 ? '' : binding.substring(dot + 1);
    final k = kit;
    if (view == 'lock') return lock!.view((context, v) => build(lockReading(v, field)));
    if (view == 'trip') return s.trip == null ? const SizedBox.shrink() : build(tripReading(s.trip!, field));
    if (view == 'temps') return s.temps == null ? const SizedBox.shrink() : build(tempsReading(s.temps!, field));
    if (k == null) return const SizedBox.shrink();
    return switch (view) {
      'hero' => k.hero((context, v) => build(heroReading(v, field))),
      'power' => k.power((context, v) => build(powerReading(v, field))),
      'mode' => s.badge != null ? build(modeReading(s.badge!, field)) : k.mode((context, v) => build(modeReading(v, field))),
      'battery' => k.battery((context, v) => build(batteryReading(v, field))),
      'range' => k.range((context, v) => build(rangeReading(v, field))),
      'clock' => k.clock((context, v) => build(clockReading(v))),
      'ride' => k.ride((context, v) => build(rideReading(v, field))),
      'nav' => k.nav((context, v) => build(navReading(v, field))),
      'media' => k.media((context, v) => build(mediaReading(v, field))),
      'motor' => k.motor((context, v) => build(motorReading(v, field))),
      'today' => k.today((context, v) => build(todayReading(v, field))),
      'charging' => k.charging((context, v) => build(chargingReading(v, field))),
      _ => const SizedBox.shrink(),
    };
  }

  /// A gauge binding's 0..1 and level now.
  Widget fraction(String binding, Widget Function(double, Level) build) {
    final dot = binding.indexOf('.');
    final view = binding.substring(0, dot), field = binding.substring(dot + 1);
    final k = kit;
    if (view == 'lock') return lock!.view((context, v) => _gauge(lockGauge(v, field), build));
    if (k == null) return const SizedBox.shrink();
    return switch (view) {
      'hero' => k.hero((context, v) => _gauge(heroGauge(v, field), build)),
      'power' => k.power((context, v) => _gauge(powerGauge(v, field), build)),
      'battery' => k.battery((context, v) => _gauge(batteryGauge(v, field), build)),
      'media' => k.media((context, v) => _gauge(mediaGauge(v, field), build)),
      'motor' => k.motor((context, v) => _gauge(motorGauge(v, field), build)),
      'charging' => k.charging((context, v) => _gauge(chargingGauge(v, field), build)),
      _ => const SizedBox.shrink(),
    };
  }

  static Widget _gauge((double, Level) g, Widget Function(double, Level) build) => build(g.$1, g.$2);

  static TextStyle _style(String family, double size, int weight, Color color, {bool tabular = false, double spacing = 0, double? height}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        letterSpacing: spacing,
        height: height,
        fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        fontFeatures: [if (tabular) const FontFeature.tabularFigures()],
        color: color,
      );

  static Alignment _align(String a) => switch (a) {
        'center' => Alignment.center,
        'right' => Alignment.centerRight,
        _ => Alignment.centerLeft,
      };

  static TextAlign _textAlign(String a) => switch (a) {
        'center' => TextAlign.center,
        'right' => TextAlign.right,
        _ => TextAlign.left,
      };

  /// One line: a figure is never cut (shrunk if it ever outgrew the widest
  /// reading the check measured), free text ends in an ellipsis.
  static Widget _line(String text, TextStyle style, String align, {required bool free}) => Align(
        alignment: _align(align),
        child: free
            ? Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, textAlign: _textAlign(align), style: style)
            : FittedBox(fit: BoxFit.scaleDown, alignment: _align(align), child: Text(text, maxLines: 1, softWrap: false, style: style)),
      );

  Widget readout(PackReadout e, _Scope s) {
    final binding = packBindings[e.bind]!;
    return look(
      mode: _usesMode([e.color]),
      badge: s.badge,
      (l) => reading(e.bind, s, (r) {
        final color = l.reading(r, l.of(e.color), stateColoured: binding.stateColoured);
        return _line(e.upperCase ? r.text.toUpperCase() : r.text, _style(e.family, e.size, e.weight, color, tabular: e.tabular, spacing: e.spacing, height: e.lineHeight), e.align, free: binding.widest == null);
      }),
    );
  }

  Widget label(PackLabel e, _Scope s) => look(
        mode: _usesMode([e.color]),
        badge: s.badge,
        (l) => _line(e.text, _style(e.family, e.size, e.weight, l.of(e.color), spacing: e.spacing, height: e.lineHeight), e.align, free: false),
      );

  // -------------------------------------------------------------- gauges

  Widget gauge(PackGauge e, _Scope s) {
    final k = kit;
    final sweep = e.entrance == 'sweep' && k != null && _dash;
    Widget paint(double reveal) => look(
          mode: _usesMode([e.fill, e.track, for (final z in e.zones) z.fill]),
          badge: s.badge,
          (l) => fraction(
            e.bind,
            (value, level) => TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: _gaugeEase,
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => CustomPaint(
                size: e.rect.size,
                painter: _GaugePainter(
                  kind: e.kind,
                  value: v,
                  track: e.track == null ? null : l.of(e.track!),
                  fill: e.fillByLevel && level != Level.normal ? (level == Level.critical ? l.p.critical : l.p.warning) : l.of(e.fill),
                  zones: e.fillByLevel ? const [] : [for (final z in e.zones) (z.from, l.of(z.fill))],
                  gap: e.gap,
                  lean: e.lean,
                  points: e.points,
                  thickness: e.thickness,
                  start: e.start,
                  sweep: e.sweep,
                  vertical: e.axis == 'vertical',
                  count: e.count,
                  reveal: reveal,
                ),
              ),
            ),
          ),
        );
    return sweep ? k.entrance((context, t) => paint(t.clamp(0.0, 1.0))) : paint(1);
  }

  // -------------------------------------------------------------- shapes

  Widget shape(PackShape e, _Scope s) => IgnorePointer(
        child: look(
          mode: _usesMode([e.fill, e.stroke]),
          badge: s.badge,
          (l) => CustomPaint(
            size: e.rect.size,
            painter: _ShapePainter(
              shape: e.shape,
              fill: e.fill == null ? null : l.of(e.fill!),
              stroke: e.stroke == null ? null : l.of(e.stroke!),
              strokeWidth: e.strokeWidth,
              radius: e.radius,
              points: e.points,
            ),
          ),
        ),
      );

  Widget image(PackImageElement e) {
    final path = theme.pictures[e.asset];
    if (path == null) return const SizedBox.shrink();
    final fit = e.fit == 'contain' ? BoxFit.contain : BoxFit.fill;
    return IgnorePointer(child: kit?.picture(path, fit: fit, opacity: e.opacity) ?? lock!.picture(path, fit: fit, opacity: e.opacity));
  }

  Widget art(PackArt e) {
    final k = kit;
    if (k == null) return const SizedBox.shrink();
    final veil = <Rect>[], clear = <Rect>[];
    void collect(List<PackElement> list, Offset at) {
      for (final x in list) {
        final r = x.rect.shift(at);
        switch (x) {
          case PackReadout() || PackLabel() || PackGauge():
            veil.add(r);
          case PackControl(name: 'modeBadge'):
            clear.add(r);
          case PackPages(:final pages):
            for (final p in pages) {
              collect(p, r.topLeft);
            }
          default:
        }
      }
    }

    collect(elements, Offset.zero);
    if (e.colors.isEmpty) return k.art(e.name, veil: veil, clear: clear);
    return look(mode: _usesMode(e.colors), (l) => k.art(e.name, veil: veil, clear: clear, accent: l.of(e.colors.first)));
  }

  // ------------------------------------------------------------ controls

  ControlStyle _controlStyle(Map<String, Object> style, _Look l) => ControlStyle(
        fill: style['fill'] is String ? l.of(style['fill']! as String) : null,
        foreground: style['foreground'] is String ? l.of(style['foreground']! as String) : null,
        border: style['border'] is String ? l.of(style['border']! as String) : null,
        radius: style['radius'] as double? ?? 16,
        fontFamily: style['fontFamily'] as String?,
        labelSize: style['labelSize'] as double? ?? 24,
        upperCase: style['upperCase'] as bool? ?? true,
        onGround: style['onGround'] as bool? ?? false,
      );

  static List<String?> _styleColours(Map<String, Object> style) => [for (final k in const ['fill', 'foreground', 'border']) style[k] as String?];

  static Map<String, Object> _primary(Map<String, Object> style) => (style['primary'] as Map<String, Object>?) ?? const {};

  /// [list], in a room of its own: their rects are relative to it.
  Widget _inner(List<PackElement> list, _Scope s) =>
      Stack(clipBehavior: Clip.none, children: [for (final x in list) placed(x, s)]);

  /// The pack's own fill and edge behind what a control holds.
  Widget _backing(PackControl e, _Look l, Widget child) {
    final st = e.style;
    final fill = st['fill'] is String ? l.of(st['fill']! as String) : null;
    final border = st['border'] is String ? l.of(st['border']! as String) : null;
    if (fill == null && border == null) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(st['radius'] as double? ?? 16),
        border: border == null ? null : Border.all(color: border, width: 2),
      ),
      child: child,
    );
  }

  /// A part of a control, in the room its elements take: they keep their
  /// rects in the control's.
  Widget _part(List<PackElement> list, Size control, _Scope at) {
    final b = _bounds(list);
    return SizedBox.fromSize(
      size: b.size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: -b.left, top: -b.top, width: control.width, height: control.height, child: _inner(list, at)),
      ]),
    );
  }

  static Rect _bounds(List<PackElement> list) => list.map((x) => x.rect).reduce((a, b) => a.expandToInclude(b));

  Widget control(PackControl e, _Scope s) {
    final size = e.rect.size;
    final inner = s.inside(e.rect.topLeft);
    final k = kit;
    if (k == null) return const SizedBox.shrink();
    Widget styled(Widget Function(ControlStyle) build) => look(mode: _usesMode(_styleColours(e.style)), (l) => build(_controlStyle(e.style, l)));
    Widget held(List<PackElement> list, _Scope at) => look(mode: _usesMode(_styleColours(e.style)), badge: at.badge, (l) => _backing(e, l, SizedBox.fromSize(size: size, child: _inner(list, at))));
    switch (e.name) {
      case 'modeBadge':
        return k.modeBadge((context, m, open) {
          final at = inner.inside(Offset.zero, badge: m);
          return held(open && e.childOpen.isNotEmpty ? e.childOpen : e.child, at);
        });
      case 'modePicker':
        return OverflowBox(
          alignment: Alignment.topLeft,
          minHeight: 0,
          maxHeight: double.infinity,
          child: styled((st) => k.modePicker(size: size, style: st, shape: e.style['rowShape'] == 'slanted' ? RowShape.slanted : RowShape.rounded)),
        );
      case 'trip':
        return k.trip((context, t, tap, reset) {
          final at = inner.inside(Offset.zero, trip: t);
          return SizedBox.fromSize(
            size: size,
            child: Stack(clipBehavior: Clip.none, children: [
              if (e.figure.isNotEmpty) Positioned.fromRect(rect: _bounds(e.figure), child: tap(_part(e.figure, size, at))),
              if (reset != null && e.reset.isNotEmpty) Positioned.fromRect(rect: _bounds(e.reset), child: reset(_part(e.reset, size, at))),
            ]),
          );
        });
      case 'temps':
        return k.temps((context, t, tap) => tap(held(e.child, inner.inside(Offset.zero, temps: t))));
      case 'appsKey':
        return styled((st) => k.appsKey(size: size, style: st));
      case 'settingsKey':
        return styled((st) => k.settingsKey(size: size, style: st));
      case 'trunkKey':
        return styled((st) => k.trunkKey(size: size, style: st));
      case 'shortcutKey':
        return styled((st) => k.shortcutKey(size: size, style: st, (context, key) {
              if (key == null) return const SizedBox.shrink();
              if (e.child.isEmpty) return key;
              return Stack(clipBehavior: Clip.none, children: [Positioned.fill(child: _inner(e.child, inner)), key]);
            }));
      case 'mediaTransport':
        return Align(
          alignment: Alignment.centerLeft,
          child: look(
            mode: _usesMode([..._styleColours(e.style), ..._styleColours(_primary(e.style))]),
            (l) => k.mediaTransport(
              keySize: math.max(PackCore.touchMin, math.min(size.height, (size.width - 16) / 3)),
              style: _controlStyle(e.style, l),
              primary: e.style['primary'] == null ? null : _controlStyle({..._primary(e.style), 'labelSize': 24.0}, l),
            ),
          ),
        );
      case 'navClose':
        return styled((st) => k.navClose(size: size, style: st));
      case 'turnArrow':
        return look(
          mode: _usesMode(_styleColours(e.style)),
          (l) => k.nav((context, n) => n.active
              ? Center(
                  child: k.turnArrow(n.instruction,
                      size: math.min(size.width, size.height),
                      color: e.style['foreground'] is String ? l.of(e.style['foreground']! as String) : l.accent,
                      hole: l.p.ink),
                )
              : const SizedBox.shrink()),
        );
      case 'volumeKey':
        return k.volumeKey(held(e.child, inner));
      case 'chargeLimitKey':
        return k.charging((context, c) => c.limit == null ? const SizedBox.shrink() : k.chargeLimitKey(held(e.child, inner)));
    }
    return const SizedBox.shrink();
  }

  // --------------------------------------------------------------- pages

  Widget pages(PackPages e, _Scope s) {
    final k = kit;
    if (k == null) return const SizedBox.shrink();
    final inner = s.inside(e.rect.topLeft);
    return look(
      (l) => k.pages(
        id: 'pack-${e.id}',
        size: e.rect.size,
        children: [for (final page in e.pages) _inner(page, inner)],
        // On any ground the check allows: an edge of ink round each dot.
        dot: (context, active) => Container(
          width: active ? 16 : 12,
          height: active ? 16 : 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: l.of(active ? e.dotActive : e.dotIdle),
            border: Border.all(color: l.p.ink, width: 2),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.kind,
    required this.value,
    required this.track,
    required this.fill,
    this.zones = const [],
    this.gap = 4,
    this.lean = 0,
    this.points = const [],
    required this.thickness,
    required this.start,
    required this.sweep,
    required this.vertical,
    required this.count,
    required this.reveal,
  });
  final String kind;
  final double value, thickness, start, sweep, reveal;
  final Color? track;
  final Color fill;
  final bool vertical;
  final int count;

  /// From where along the gauge the fill is another colour.
  final List<(double, Color)> zones;
  final double gap, lean;
  final List<Offset> points;

  Color _fillAt(double at) {
    var c = fill;
    for (final (from, z) in zones) {
      if (at + 1e-9 >= from) c = z;
    }
    return c;
  }

  /// [fill] over the stretch [a]..[b] of the gauge, split where a zone starts.
  void _zoned(double a, double b, void Function(double from, double to, Color c) paint) {
    final cuts = [a, for (final (from, _) in zones) if (from > a && from < b) from, b];
    for (var i = 0; i + 1 < cuts.length; i++) {
      paint(cuts[i], cuts[i + 1], _fillAt(cuts[i]));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = value.clamp(0.0, 1.0);
    switch (kind) {
      case 'arc':
        final r = math.max(0.0, math.min(size.width, size.height) / 2 - thickness / 2);
        final oval = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..strokeCap = StrokeCap.round;
        final a0 = start * math.pi / 180, full = sweep * math.pi / 180 * reveal;
        if (track case final t?) canvas.drawArc(oval, a0, full, false, paint..color = t);
        if (v > 0) _zoned(0, v, (from, to, c) => canvas.drawArc(oval, a0 + full * from, full * (to - from), false, paint..color = c));
      case 'bar':
        final cross = math.min(thickness, vertical ? size.width : size.height);
        final along = (vertical ? size.height : size.width) * reveal;
        final radius = Radius.circular(cross / 2);
        Rect part(double f) => vertical
            ? Rect.fromLTWH((size.width - cross) / 2, size.height - along * f, cross, along * f)
            : Rect.fromLTWH(0, (size.height - cross) / 2, along * f, cross);
        if (track case final t?) canvas.drawRRect(RRect.fromRectAndRadius(part(1), radius), Paint()..color = t);
        if (v > 0 && zones.isEmpty) canvas.drawRRect(RRect.fromRectAndRadius(part(v), radius), Paint()..color = fill);
        if (v > 0 && zones.isNotEmpty) {
          canvas.save();
          canvas.clipRRect(RRect.fromRectAndRadius(part(v), radius));
          _zoned(0, v, (from, to, c) {
            final r = vertical
                ? Rect.fromLTRB(0, size.height - along * to, size.width, size.height - along * from)
                : Rect.fromLTRB(along * from, 0, along * to, size.height);
            canvas.drawRect(r, Paint()..color = c);
          });
          canvas.restore();
        }
      case 'path':
        if (points.length < 2) return;
        final path = Path()..addPolygon(points, false);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final metrics = path.computeMetrics().toList();
        final length = metrics.fold<double>(0, (a, m) => a + m.length);
        void along(double from, double to, Color c) {
          var at = 0.0;
          for (final m in metrics) {
            final s = (from * length - at).clamp(0.0, m.length), e = (to * length - at).clamp(0.0, m.length);
            if (e > s) canvas.drawPath(m.extractPath(s, e), paint..color = c);
            at += m.length;
          }
        }
        if (track case final t?) along(0, reveal, t);
        if (v > 0) _zoned(0, v * reveal, along);
      default:
        final cross = math.min(thickness, vertical ? size.width : size.height);
        final along = vertical ? size.height : size.width;
        final each = (along - gap * (count - 1)) / count;
        final lit = (v * count).round();
        final shown = (count * reveal).ceil();
        for (var i = 0; i < shown; i++) {
          final o = i * (each + gap);
          final r = vertical
              ? Rect.fromLTWH((size.width - cross) / 2, size.height - o - each, cross, each)
              : Rect.fromLTWH(o, (size.height - cross) / 2, each, cross);
          final c = i < lit ? _fillAt(i / count) : track;
          if (c == null) continue;
          if (lean > 0 && !vertical) {
            // A slanted cut: the top edge set right of the foot by [lean] of the height.
            final l = math.min(r.height * lean, r.width * 0.45);
            canvas.drawPath(
                Path()..addPolygon([Offset(r.left + l, r.top), Offset(r.right, r.top), Offset(r.right - l, r.bottom), Offset(r.left, r.bottom)], true),
                Paint()..color = c);
          } else {
            canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = c);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_GaugePainter o) =>
      o.value != value || o.fill != fill || o.track != track || o.reveal != reveal || o.kind != kind || o.thickness != thickness || o.zones.length != zones.length ||
      [for (var i = 0; i < zones.length; i++) zones[i] != o.zones[i]].any((x) => x);
}

class _ShapePainter extends CustomPainter {
  _ShapePainter({required this.shape, required this.fill, required this.stroke, required this.strokeWidth, required this.radius, required this.points});
  final String shape;
  final Color? fill, stroke;
  final double strokeWidth, radius;
  final List<Offset> points;

  Path _path(Size size) {
    final r = Offset.zero & size;
    return switch (shape) {
      'rrect' => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius))),
      'circle' => Path()..addOval(r),
      'poly' => Path()..addPolygon(points, true),
      // Along the rect's longer side, through its middle.
      'line' => size.width >= size.height
          ? (Path()
            ..moveTo(0, size.height / 2)
            ..lineTo(size.width, size.height / 2))
          : (Path()
            ..moveTo(size.width / 2, 0)
            ..lineTo(size.width / 2, size.height)),
      _ => Path()..addRect(r),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    if (fill case final f? when shape != 'line') canvas.drawPath(path, Paint()..color = f);
    final s = stroke ?? (shape == 'line' ? fill : null);
    if (s != null && (strokeWidth > 0 || shape == 'line')) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth > 0 ? strokeWidth : 2
          ..color = s,
      );
    }
  }

  @override
  bool shouldRepaint(_ShapePainter o) => o.fill != fill || o.stroke != stroke || o.shape != shape || o.radius != radius || o.strokeWidth != strokeWidth;
}
