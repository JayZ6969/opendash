import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/theme_pack/pack_bindings.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';

import '../conformance/extremes_test.dart' as extremes;
import '../conformance/support.dart';

/// Every field a theme gets from the kit: the binding that carries it, or
/// why a pack is not given it.
const fields = <String, String>{
  'HeroView.kind': 'drives hero.text (P, R, H)',
  'HeroView.text': 'hero.text',
  'HeroView.unit': 'hero.unit',
  'HeroView.stale': 'core colours the readout',
  'HeroView.word': 'drives hero.word',
  'HeroView.wordText': 'hero.word',
  'HeroView.dial': 'hero.dial',
  'HeroView.dialMax': 'a dial\'s ticks are core\'s, phase 3',
  'PowerView.kw': 'power.kw',
  'PowerView.fraction': 'power.fraction',
  'PowerView.regen': 'core colours the gauge',
  'PowerView.limited': 'power.limitedWord',
  'ModeView.kind': 'drives mode.label and its colour',
  'ModeView.label': 'mode.label',
  'ModeView.mode': 'drives the mode colour',
  'ModeView.changeable': 'core\'s mode badge decides',
  'BatteryView.soc': 'battery.soc',
  'BatteryView.level': 'core colours the readout, and fillByLevel',
  'BatteryView.charging': 'core colours the readout',
  'BatteryView.seen': 'core colours the readout',
  'RangeView.value': 'range.value',
  'RangeView.unit': 'range.unit',
  'RangeView.approx': 'core colours the readout',
  'RangeView.limp': 'core colours the readout',
  'RangeView.seen': 'core colours the readout',
  'RangeView.peek': 'drives range.word',
  'RangeView.word': 'range.word',
  'RangeView.level': 'core colours the readout',
  'BatteryAsideView.shown': 'core\'s panel logic, no pack panel names it',
  'BatteryAsideView.battery': 'as BatteryView',
  'BatteryAsideView.range': 'as RangeView',
  'BatteryAsideView.socText': 'battery.soc',
  'BatteryAsideView.rangeText': 'range.value',
  'RideView.odo': 'ride.odo',
  'RideView.odoSeen': 'core colours the readout',
  'RideView.distanceUnit': 'ride.unit',
  'TripView.ride': 'core\'s trip control decides',
  'TripView.value': 'trip.value',
  'TripView.distanceUnit': 'trip.unit',
  'TripView.text': 'trip.value',
  'NavView.active': 'when: navActive',
  'NavView.instruction': 'nav.instruction',
  'NavView.distance': 'nav.distance',
  'NavView.time': 'nav.time',
  'NavView.total': 'nav.total',
  'NavView.totals': 'nav.total and nav.time',
  'MediaView.hasTrack': 'when: mediaHasTrack',
  'MediaView.title': 'media.title',
  'MediaView.subtitle': 'media.subtitle',
  'MediaView.playing': 'core\'s transport draws it',
  'MediaView.progress': 'media.progress',
  'TempView.text': 'temps.text',
  'TempView.level': 'core colours the readout',
  'TempsView.part': 'core\'s temps control decides',
  'TempsView.heat': 'core colours the readout',
  'TempsView.all': 'core\'s temps control decides',
  'TempsView.motor': 'temps.motor',
  'TempsView.controller': 'temps.controller',
  'TempsView.bms': 'temps.bms',
  'TempsView.pack': 'temps.pack',
  'TempsView.unit': 'temps.unit',
  'TempsView.single': 'temps.text',
  'MotorView.torque': 'motor.torque',
  'MotorView.torqueFraction': 'motor.torqueFraction',
  'MotorView.rpm': 'motor.rpm',
  'MotorView.motor': 'motor.motorTemp',
  'MotorView.controller': 'motor.controllerTemp',
  'MotorView.bms': 'motor.bmsTemp',
  'MotorView.pack': 'motor.packTemp',
  'MotorView.tempUnit': 'motor.tempUnit',
  'TodayView.rideDistance': 'today.rideDistance',
  'TodayView.distance': 'today.distance',
  'TodayView.top': 'today.top',
  'TodayView.average': 'today.average',
  'TodayView.used': 'today.used',
  'TodayView.regen': 'today.regen',
  'TodayView.efficiency': 'today.efficiency',
  'TodayView.modes': 'a list: a later binding',
  'TodayView.distanceUnit': 'today.distanceUnit',
  'TodayView.speedUnit': 'today.speedUnit',
  'TodayView.efficiencyUnit': 'today.efficiencyUnit',
  'ChargingView.soc': 'charging.soc',
  'ChargingView.whole': 'charging.soc',
  'ChargingView.tenth': 'charging.tenth',
  'ChargingView.shownSoc': 'charging.soc',
  'ChargingView.status': 'charging.status',
  'ChargingView.statusBesideMode': 'charging.status',
  'ChargingView.charging': 'core colours the readout',
  'ChargingView.complete': 'core colours the readout',
  'ChargingView.notCharging': 'core colours the readout',
  'ChargingView.balancing': 'charging.status says it',
  'ChargingView.charger': 'charging.status says it',
  'ChargingView.to80At': 'charging.to80At',
  'ChargingView.fullAt': 'charging.fullAt',
  'ChargingView.rateKw': 'charging.rateKw',
  'ChargingView.addedKwh': 'charging.addedKwh',
  'ChargingView.started': 'charging.started',
  'ChargingView.pack': 'charging.packTemp',
  'ChargingView.tempUnit': 'charging.tempUnit',
  'ChargingView.limit': 'charging.limit',
  'ChargingView.ranges': 'a list: a later binding',
  'ChargingView.distanceUnit': 'charging.distanceUnit',
  'LockView.time': 'lock.time',
  'LockView.date': 'lock.date',
  'LockView.soc': 'lock.soc',
  'LockView.socSeen': 'core colours the readout',
  'LockView.level': 'core colours the readout, and lock.level',
  'LockView.range': 'lock.range',
  'LockView.rangeDim': 'core colours the readout',
  'LockView.limp': 'core colours the readout',
  'LockView.rangeLevel': 'core colours the readout',
  'LockView.unit': 'lock.unit',
  'LockView.charge': 'lock.charge',
  'LockView.notCharging': 'core colours the readout',
};

/// Bindings no single field carries: made from one.
const derived = {'battery.level', 'charging.level', 'lock.level', 'clock'};

Map<String, List<String>> viewFields() {
  final s = File('lib/themes/engine/readouts.dart').readAsStringSync();
  return {
    for (final m in RegExp(r'^class (\w+View) \{(.*?)^\}', multiLine: true, dotAll: true).allMatches(s))
      m.group(1)!: [
        for (final f in RegExp(r'^  final [\w<>?, ]+ (\w+);', multiLine: true).allMatches(m.group(2)!)) f.group(1)!,
        for (final g in RegExp(r'^  [\w<>?]+ get (\w+)\b', multiLine: true).allMatches(m.group(2)!))
          if (g.group(1) != 'hashCode') g.group(1)!,
      ],
  };
}

/// What the kit handed the probe, latest last.
class _Seen {
  HeroView? hero;
  PowerView? power;
  ModeView? mode;
  BatteryView? battery;
  RangeView? range;
  String? clock;
  RideView? ride;
  TripView? trip;
  NavView? nav;
  TempsView? temps;
  MotorView? motor;
  TodayView? today;
  ChargingView? charging;
  LockView? lock;
}

var _seen = _Seen();

class _Probe extends DashSkin {
  const _Probe();
  @override
  String get id => 'probe';
  @override
  String get name => 'Probe';
  @override
  List<PaletteSpec> get palettes => classicTheme.palettes;
  @override
  List<ProtectedRegion> get protectedRegions => const [];

  static Widget _none() => const SizedBox.shrink();

  @override
  Widget buildCluster(ClusterKit kit) => Stack(children: [
        kit.hero((_, v) => (_seen.hero = v, _none()).$2),
        kit.power((_, v) => (_seen.power = v, _none()).$2),
        kit.mode((_, v) => (_seen.mode = v, _none()).$2),
        kit.battery((_, v) => (_seen.battery = v, _none()).$2),
        kit.range((_, v) => (_seen.range = v, _none()).$2),
        kit.clock((_, v) => (_seen.clock = v, _none()).$2),
        kit.ride((_, v) => (_seen.ride = v, _none()).$2),
        kit.nav((_, v) => (_seen.nav = v, _none()).$2),
        kit.motor((_, v) => (_seen.motor = v, _none()).$2),
        kit.today((_, v) => (_seen.today = v, _none()).$2),
        kit.trip((_, v, tap, reset) => (_seen.trip = v, _none()).$2),
        kit.temps((_, v, tap) => (_seen.temps = v, _none()).$2),
      ]);

  @override
  Widget? buildChargingFace(ClusterKit kit) => kit.charging((_, v) => (_seen.charging = v, _none()).$2);

  @override
  Widget? buildLockFace(LockKit kit) => kit.view((_, v) => (_seen.lock = v, _none()).$2);
}

String _t(TempView t) => t.text ?? '—';

/// Each text binding's live reading, as the interpreter will draw it.
Map<String, String> _readings(_Seen s) => {
      if (s.hero case final h?) ...{'hero.text': h.text, 'hero.unit': h.unit, 'hero.word': h.wordText ?? ''},
      if (s.power case final p?) ...{'power.kw': p.kw.toStringAsFixed(1), 'power.limitedWord': p.limited ? 'LIMITED' : ''},
      'mode.label': ?s.mode?.label,
      if (s.battery case final b?) 'battery.soc': b.soc == null ? '—' : '${b.soc}%',
      if (s.range case final r?) ...{'range.value': r.value == null ? '—' : '${r.value}', 'range.unit': r.unit, 'range.word': r.word},
      'clock': ?s.clock,
      if (s.ride case final r?) ...{'ride.odo': r.odo ?? '—', 'ride.unit': r.distanceUnit},
      if (s.trip case final t?) ...{'trip.value': t.text, 'trip.unit': t.distanceUnit},
      if (s.temps case final t?) ...{
        'temps.text': _t(t.single),
        'temps.unit': t.unit,
        'temps.motor': _t(t.motor),
        'temps.controller': _t(t.controller),
        'temps.bms': _t(t.bms),
        'temps.pack': _t(t.pack),
      },
      if (s.motor case final m?) ...{
        'motor.torque': m.torque,
        'motor.rpm': m.rpm,
        'motor.motorTemp': _t(m.motor),
        'motor.controllerTemp': _t(m.controller),
        'motor.bmsTemp': _t(m.bms),
        'motor.packTemp': _t(m.pack),
        'motor.tempUnit': m.tempUnit,
      },
      if (s.today case final t?) ...{
        'today.rideDistance': t.rideDistance,
        'today.distance': t.distance,
        'today.top': t.top,
        'today.average': t.average,
        'today.used': t.used,
        'today.regen': t.regen,
        'today.efficiency': t.efficiency ?? '—',
        'today.distanceUnit': t.distanceUnit,
        'today.speedUnit': t.speedUnit,
        'today.efficiencyUnit': t.efficiencyUnit,
      },
      if (s.charging case final c?) ...{
        'charging.soc': c.shownSoc == null ? '—' : '${c.shownSoc}',
        'charging.tenth': c.tenth ?? '',
        'charging.to80At': c.to80At ?? '',
        'charging.fullAt': c.fullAt ?? '',
        'charging.rateKw': c.rateKw ?? '',
        'charging.addedKwh': c.addedKwh,
        'charging.started': c.started ?? '',
        'charging.packTemp': _t(c.pack),
        'charging.tempUnit': c.tempUnit,
        'charging.limit': c.limit == null ? '' : '${c.limit}%',
        'charging.distanceUnit': c.distanceUnit,
      },
      if (s.lock case final l?) ...{
        'lock.time': l.time,
        'lock.soc': l.soc == null ? '—' : '${l.soc}%',
        'lock.range': l.range == null ? '—' : '${l.range}',
        'lock.unit': l.unit,
      },
    };

double _width(String s) => (TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontFamily: 'Archivo', fontSize: 40)),
      textDirection: TextDirection.ltr,
    )..layout())
        .width;

void main() {
  test('every field a theme gets is a binding, or left out for a reason', () {
    final parsed = {for (final MapEntry(:key, :value) in viewFields().entries) for (final f in value) '$key.$f'};
    expect(parsed, fields.keys.toSet());
    final named = {for (final v in fields.values) for (final w in RegExp(r'[a-z]+\.[a-zA-Z0-9]+').allMatches(v)) w.group(0)!};
    final bound = {...named.where(packBindings.containsKey), ...derived};
    expect(packBindings.keys.toSet().difference(bound), isEmpty, reason: 'a binding no field carries');
    for (final v in fields.values) {
      if (RegExp(r'^[a-z]+\.[a-zA-Z0-9]+$').hasMatch(v)) expect(packBindings, contains(v));
    }
  });

  test('the names the spec gives are there', () {
    for (final n in const [
      'hero.text', 'hero.unit', 'hero.word', 'hero.dial', 'power.kw', 'power.fraction', 'power.limitedWord', 'mode.label', //
      'battery.soc', 'battery.level', 'range.value', 'range.unit', 'clock', 'trip.value', 'ride.odo', 'media.title', //
      'media.subtitle', 'media.progress',
    ]) {
      expect(packBindings, contains(n));
    }
  });

  test('the trip and the temperatures are bound only inside their controls; nothing on the lock names', () {
    for (final MapEntry(:key, :value) in packBindings.entries) {
      if (key.startsWith('trip.')) expect(value.onlyInside, 'trip', reason: key);
      if (key.startsWith('temps.')) expect(value.onlyInside, 'temps', reason: key);
      if (!key.startsWith('trip.') && !key.startsWith('temps.')) expect(value.onlyInside, isNull, reason: key);
    }
    expect(packBindings.keys.where((k) => k.startsWith('lock.') && k.contains('name')), isEmpty);
  });

  test('a gauge binds a fraction, text has its widest reading unless it is free text', () {
    const free = {'nav.instruction', 'nav.distance', 'nav.time', 'nav.total', 'media.title', 'media.subtitle', 'charging.status', 'lock.date', 'lock.charge'};
    for (final MapEntry(:key, :value) in packBindings.entries) {
      if (value.kind == BindKind.text) expect(value.widest == null, free.contains(key), reason: key);
    }
  });

  group('the widest reading is the widest', () {
    setUp(() => _seen = _Seen());
    setUpAll(loadDashFonts);
    for (final (where, scenes) in [('dash', extremes.dashboard), ('lock', extremes.lock), ('charging', extremes.charging)]) {
      for (final MapEntry(key: name, value: extreme) in scenes.entries) {
        for (final palette in [classicTheme.defaultNight, classicTheme.defaultDay!]) {
          testWidgets('$where: $name, ${palette.id}', (tester) async {
            final d = await Dash.boot(tester, profiles.first, theme: const _Probe());
            d.container.read(themeProvider.notifier).setTheme(palette.palette);
            if (where == 'lock') d.vehicle.setLocked(true);
            if (where == 'charging') d.vehicle.setCharging(true);
            await d.settle();
            extreme(d);
            await d.settle();
            await tester.pump(const Duration(seconds: 2));
            await d.settle();
            final wider = <String>[];
            for (final MapEntry(:key, :value) in _readings(_seen).entries) {
              final widest = packBindings[key]!.widest;
              if (widest != null && _width(value) > _width(widest) + 0.5) wider.add('$key: "$value" is wider than "$widest"');
            }
            expect(wider, isEmpty);
          });
        }
      }
    }
  });
}
