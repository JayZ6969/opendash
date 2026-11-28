import 'dart:math' as math;
import 'dart:ui';

/// The measuring behind Settings → Developer → Touch test. The sizes in
/// `DashTouch` and the tap slop came from guidelines and screenshots; this
/// is how they are checked against fingers on the scooter's own glass.
/// Everything here is in design pixels, and nothing here draws.

/// One target the rider is asked to tap.
class TapTrial {
  const TapTrial(this.size, this.centre, {required this.edge});
  final double size;
  final Offset centre;

  /// Against a side of the panel, where a bezel or a mirror stalk is in the
  /// way, rather than in the middle.
  final bool edge;

  Rect get rect => Rect.fromCenter(center: centre, width: size, height: size);
}

/// The sizes asked for: the keypad's, the touch floor, a strip target and
/// one below anything OpenDash draws, to find where misses begin.
const tapSizes = [112.0, 80.0, 64.0, 48.0];

/// Every size once in the middle and once in each corner of [area], the
/// sizes mixed so a miss is not a rider learning one size. [top] is kept
/// free along the upper side, for what reaches down into the area from
/// above it.
List<TapTrial> tapPlan(Size area, {Rect? keepClear, double top = 0}) {
  const inset = 12.0;
  Offset place(int spot, double size) {
    final h = size / 2 + inset;
    return switch (spot) {
      0 => area.center(Offset.zero),
      1 => Offset(h, h + top),
      2 => Offset(area.width - h, h + top),
      3 => Offset(h, area.height - h),
      _ => Offset(area.width - h, area.height - h),
    };
  }

  return [
    for (var spot = 0; spot < 5; spot++)
      for (var i = 0; i < tapSizes.length; i++)
        () {
          final size = tapSizes[(i + spot) % tapSizes.length];
          var centre = place(spot, size);
          final clear = keepClear?.inflate(size / 2 + inset);
          if (clear != null && clear.contains(centre)) centre = Offset(centre.dx, clear.bottom);
          return TapTrial(size, centre, edge: spot != 0);
        }(),
  ];
}

/// A finger from down to up: where, when, and whether the panel dropped it.
class Stroke {
  Stroke(this.down, this.downMicros)
      : last = down,
        lastMicros = downMicros;

  final Offset down;
  final int downMicros;
  Offset last;
  int lastMicros;

  /// The farthest it got from where it went down.
  double travel = 0;

  /// The longest wait between two reports while it moved: a panel that
  /// stops reporting mid-swipe shows here.
  int maxGapMicros = 0;
  int samples = 1;

  void move(Offset at, int micros) {
    maxGapMicros = math.max(maxGapMicros, micros - lastMicros);
    travel = math.max(travel, (at - down).distance);
    last = at;
    lastMicros = micros;
    samples++;
  }

  int get ms => ((lastMicros - downMicros) / 1000).round();
  int get maxGapMs => (maxGapMicros / 1000).round();
}

/// What one tap at a target was.
Map<String, Object?> scoreTap(TapTrial trial, Stroke s, {required double slop, bool cancelled = false}) {
  final off = s.down - trial.centre;
  return {
    'size': trial.size.round(),
    'edge': trial.edge,
    'hit': !cancelled && trial.rect.contains(s.down),
    // From the middle of the target: a steady lean one way is the panel or
    // the rider's angle, and a spread is the finger.
    'dx': off.dx.round(),
    'dy': off.dy.round(),
    'miss': math.max(0, off.distance - trial.size / 2).round(),
    'travel': s.travel.round(),
    // Would the tap have been taken as a drag by the app's own gestures?
    'slid': s.travel > slop,
    'ms': s.ms,
    if (cancelled) 'cancelled': true,
  };
}

enum SwipeDir { left, right, up, down }

/// What one swipe was against the direction asked for.
Map<String, Object?> scoreSwipe(SwipeDir dir, Stroke s, {bool cancelled = false}) {
  final d = s.last - s.down;
  final along = switch (dir) {
    SwipeDir.left => -d.dx,
    SwipeDir.right => d.dx,
    SwipeDir.up => -d.dy,
    SwipeDir.down => d.dy,
  };
  final across = (dir == SwipeDir.left || dir == SwipeDir.right ? d.dy : d.dx).abs();
  final ms = math.max(1, s.ms);
  return {
    'dir': dir.name,
    'along': along.round(),
    'across': across.round(),
    'ms': s.ms,
    'speed': (along / ms * 1000).round(),
    'max_gap_ms': s.maxGapMs,
    'samples': s.samples,
    // The page view's own rule of thumb: far enough, and mostly the right way.
    'ok': !cancelled && along >= swipeMin && across <= along,
    if (cancelled) 'cancelled': true,
  };
}

const swipeMin = 120.0;

/// One drag of the knob: [from] and [to] as fractions of the track.
class DragTrial {
  const DragTrial(this.from, this.to);
  final double from;
  final double to;
}

const dragPlan = [DragTrial(0.1, 0.9), DragTrial(0.9, 0.1), DragTrial(0.3, 0.6), DragTrial(0.8, 0.55)];

Map<String, Object?> scoreDrag(
  DragTrial trial,
  Stroke s, {
  required double track,
  required bool grabbed,
  required double grabOff,
  required double knobAt,
  bool cancelled = false,
}) =>
    {
      'span': ((trial.to - trial.from) * track).round(),
      'grabbed': grabbed,
      'grab_off': grabOff.round(),
      'end_off': (knobAt - trial.to * track).round(),
      'ms': s.ms,
      'max_gap_ms': s.maxGapMs,
      'samples': s.samples,
      if (cancelled) 'cancelled': true,
    };

int _median(List<int> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

/// One line per run for the log, and what the last screen shows.
Map<String, Object?> summarise({
  required List<Map<String, Object?>> taps,
  required List<Map<String, Object?>> drags,
  required List<Map<String, Object?>> swipes,
  Map<String, Object?>? scroll,
}) {
  final hits = <String, String>{};
  for (final size in tapSizes) {
    for (final edge in [false, true]) {
      final of = taps.where((t) => t['size'] == size.round() && t['edge'] == edge).toList();
      if (of.isEmpty) continue;
      hits['${size.round()}${edge ? '_edge' : ''}'] = '${of.where((t) => t['hit'] == true).length}/${of.length}';
    }
  }
  int mean(String key) => taps.isEmpty ? 0 : (taps.map((t) => t[key] as int).reduce((a, b) => a + b) / taps.length).round();
  final travels = [...taps.map((t) => t['travel'] as int)]..sort();
  return {
    'taps': taps.length,
    'hits': hits,
    'lean_dx': mean('dx'),
    'lean_dy': mean('dy'),
    'spread': _median([for (final t in taps) math.sqrt(math.pow(t['dx'] as int, 2) + math.pow(t['dy'] as int, 2)).round()]),
    'travel_p90': travels.isEmpty ? 0 : travels[(travels.length * 0.9).floor().clamp(0, travels.length - 1)],
    'slid': taps.where((t) => t['slid'] == true).length,
    'drag_end_off': _median([for (final d in drags) (d['end_off'] as int).abs()]),
    'drag_grab_missed': drags.where((d) => d['grabbed'] != true).length,
    'swipes_ok': '${swipes.where((s) => s['ok'] == true).length}/${swipes.length}',
    'max_gap_ms': [
      0,
      for (final s in [...drags, ...swipes]) s['max_gap_ms'] as int,
    ].reduce(math.max),
    'cancelled': [...taps, ...drags, ...swipes].where((e) => e['cancelled'] == true).length,
    'scroll': ?scroll,
  };
}
