import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/theme/tokens.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/themes/engine/core_kit.dart' show modePickerOpenProvider;
import 'package:opendash/themes/registry.dart';

import 'support.dart';

/// What the dashboard puts on the glass, by key. Nothing in this list may
/// share glass with anything else in it, in any scene, on either panel:
/// 2026-11-28, a taller ladder ran its top row into the speed-limit sign and
/// under the alert banner, and a taller nav bar cut the power readout.
const regions = [
  'status-clock',
  'status-apps',
  'status-settings',
  'status-wifi',
  'status-bt',
  'status-bell',
  'status-beam-auto',
  'status-position-light',
  'status-temp',
  'status-service',
  'status-cell-warning',
  'telltale-strip-position',
  'alert-banner',
  'mode-ladder',
  'dash-trunk',
  'resume-projection',
  'speed-numeral',
  'speed-unit',
  'power-readout',
  'range-value',
  'range-caption',
  'dot-0',
  'dot-1',
  'dot-2',
  'ctl-handle',
  'battery-ring',
  'nav-close',
  'nav-totals',
  'trip-reset',
  'trip-hint',
  'trip-this-ride',
  'trip-today-km',
  'trip-top',
  'trip-avg',
  'trip-energy',
  'trip-regen',
  'efficiency',
  'mode-bar-eco',
  'mode-bar-normal',
  'mode-bar-sport',
  'mode-bar-hyper',
  'mode-bar-custom',
  'np-prev',
  'np-play',
  'np-next',
];

/// Taps, with the smallest each may be: wide, tall.
const taps = {
  'status-apps': (DashTouch.control, DashTouch.control),
  'status-settings': (DashTouch.control, DashTouch.control),
  'status-wifi': (DashTouch.control, DashTouch.control),
  'status-bt': (DashTouch.control, DashTouch.control),
  'status-bell': (DashTouch.control, DashTouch.control),
  'trip-reset': (DashTouch.min, DashTouch.control),
  'trip-hint': (DashTouch.min, DashTouch.control),
  'nav-close': (DashTouch.min, DashTouch.control),
  'np-prev': (DashTouch.min, DashTouch.control),
  'np-play': (DashTouch.control, DashTouch.control),
  'np-next': (DashTouch.min, DashTouch.control),
  'dot-0': (60.0, DashTouch.min),
  'dot-1': (60.0, DashTouch.min),
  'dot-2': (60.0, DashTouch.min),
  'dash-trunk': (DashTouch.min, DashTouch.min),
  // A fifth row under an alert banner: see ModeLadder.rowHeightFor.
  'mode-row-normal': (DashTouch.min, 54.0),
  // Under an alert banner the panel drops to its compact keys.
  'ctl-hazard': (DashTouch.min, DashTouch.min),
  'ctl-beam': (DashTouch.min, DashTouch.min),
  'ctl-brightness': (DashTouch.min, DashTouch.min),
};

/// Apex's leaf keys (a card that holds a key is left out: a key inside its
/// own card is not two things sharing glass).
const apexRegions = [
  'status-apps',
  'status-settings',
  'status-wifi',
  'status-bt',
  'status-bell',
  'status-beam-auto',
  'status-position-light',
  'status-temp',
  'status-service',
  'status-cell-warning',
  'alert-banner',
  'apex-power',
  'apex-hero',
  'apex-caption',
  'apex-slash',
  'mode-badge',
  'apex-soc',
  'apex-range',
  'apex-clock',
  'apex-panel-dot-0',
  'apex-panel-dot-1',
  'apex-panel-dot-2',
  'apex-perf-power',
  'apex-perf-torque',
  'apex-perf-rpm',
  'apex-perf-bar',
  'apex-temp-motor',
  'apex-temp-controller',
  'apex-temp-bms',
  'apex-temp-pack',
  'apex-today-ride',
  'apex-today-distance',
  'apex-today-top',
  'apex-today-avg',
  'apex-today-used',
  'apex-today-regen',
  'apex-today-efficiency',
  'apex-mode-eco',
  'apex-mode-normal',
  'apex-mode-sport',
  'apex-mode-hyper',
  'apex-mode-custom',
  // The charging face.
  'apex-charge-band',
  'apex-charge-badge',
  'apex-charge-80',
  'apex-charge-full',
  'apex-charge-done',
  'apex-charge-added',
  'apex-charge-started',
  'apex-charge-panel-dot-0',
  'apex-charge-panel-dot-1',
  'apex-charge-panel-dot-2',
  'apex-charge-range',
  'apex-charge-pack',
  'apex-charge-charger',
  'charge-limit-key',
  'apex-range-eco',
  'apex-range-normal',
  'apex-range-sport',
  'apex-range-hyper',
  'apex-range-custom',
  'apex-history-0',
  'apex-history-1',
  'apex-history-2',
  'apex-history-3',
  'apex-history-4',
  'trip-reset',
  'nav-close',
  'np-prev',
  'np-play',
  'np-next',
  'maps-key',
  'apps-key',
  'settings-key',
  'dash-trunk',
];

const apexTaps = {
  'status-apps': (DashTouch.control, DashTouch.control),
  'status-settings': (DashTouch.control, DashTouch.control),
  'mode-badge': (DashTouch.min, DashTouch.min),
  'trip-reset': (DashTouch.min, DashTouch.control),
  'nav-close': (DashTouch.min, DashTouch.min),
  'np-prev': (DashTouch.min, DashTouch.min),
  'np-play': (DashTouch.min, DashTouch.min),
  'np-next': (DashTouch.min, DashTouch.min),
  'maps-key': (DashTouch.min, DashTouch.min),
  'apps-key': (DashTouch.min, DashTouch.min),
  'settings-key': (DashTouch.min, DashTouch.min),
  'dash-trunk': (DashTouch.min, DashTouch.min),
  'mode-row-normal': (DashTouch.min, DashTouch.min),
  'ctl-hazard': (DashTouch.min, DashTouch.min),
  'ctl-beam': (DashTouch.min, DashTouch.min),
  'ctl-brightness': (DashTouch.min, DashTouch.min),
  'apex-panel-dot-0': (DashTouch.min, DashTouch.min),
  'apex-panel-dot-1': (DashTouch.min, DashTouch.min),
  'apex-panel-dot-2': (DashTouch.min, DashTouch.min),
  'apex-charge-panel-dot-0': (DashTouch.min, DashTouch.min),
  'apex-charge-panel-dot-1': (DashTouch.min, DashTouch.min),
  'apex-charge-panel-dot-2': (DashTouch.min, DashTouch.min),
  'charge-limit-key': (DashTouch.min, DashTouch.min),
};

/// Every registered theme has its lists here, or this test fails.
final regionsFor = {'classic': regions, 'apex': apexRegions};
final tapsFor = {'classic': taps, 'apex': apexTaps};

typedef Scene = Future<void> Function(Dash d);

Future<void> _page(Dash d, String dot) async {
  await d.settle();
  await d.tester.tap(find.byKey(ValueKey(dot)));
}

/// Scenes only one theme has: its own pages, its own charging face.
const themeOnly = {
  'Apex performance page, riding hot': 'apex',
  'Apex today page, every row and My Mode': 'apex',
  'charging fast, hyper, limit set': 'apex',
  'charging at home, 87 %': 'apex',
  'charged': 'apex',
  'charging, range by mode with My Mode': 'apex',
  'charging, history page': 'apex',
  'mode picker open': 'apex',
};

final scenes = <String, Scene>{
  'ready, stopped': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setSpeed(0);
  },
  'ready with My Mode': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setCustomRideSetUp(true);
  },
  'stopped with media, nav and every tell-tale': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setCustomRideSetUp(true);
    d.vehicle.setBtConnected(true);
    d.vehicle.setMediaPlaying(true);
    d.vehicle.setNavDirection('Turn right onto Mahatma Gandhi Road', distance: '350 m');
    d.vehicle.setBatteryTemp(52);
    d.vehicle.setHighBeam(true);
    d.vehicle.setPositionLight(true);
    d.vehicle.setNotification(true);
  },
  'riding with nav and media': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setCustomRideSetUp(true);
    d.vehicle.setMediaPlaying(true);
    d.vehicle.setNavDirection('Turn right onto Mahatma Gandhi Road', distance: '350 m');
    d.vehicle.setSideStand(false);
    d.vehicle.setSpeed(52);
    d.vehicle.setTurnLeft(true);
  },
  'riding with a fault, low battery and My Mode': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setCustomRideSetUp(true);
    d.vehicle.setSideStand(false);
    d.vehicle.setSpeed(52);
    d.vehicle.setFault(true);
    d.vehicle.setFaultCode('P0A1F');
    d.vehicle.setBattery(8);
  },
  'trip page, every row and My Mode': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setCustomRideSetUp(true);
    d.vehicle.setEfficiency(38);
    d.container.read(widgetPageProvider.notifier).set(2);
  },
  'parked, a trip meter never reset': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.vehicle.setMediaPlaying(false);
    d.vehicle.setOdometer(188234);
    d.vehicle.setTrip(188230.2);
  },
  'mode picker open': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.container.read(modePickerOpenProvider.notifier).toggle();
  },
  'control panel open': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.container.read(controlPanelOpenProvider.notifier).open();
  },
  'Apex performance page, riding hot': (d) async {
    await _page(d, 'apex-panel-dot-1');
    d.vehicle
      ..setVehicleState(VehicleState.ready)
      ..setSideStand(false)
      ..setSpeed(88)
      ..setPower(9.6)
      ..setMcuTemp(112)
      ..setMotorTemp(131)
      ..setPduTemp(96);
  },
  'Apex today page, every row and My Mode': (d) async {
    d.vehicle
      ..setVehicleState(VehicleState.ready)
      ..setCustomRideSetUp(true)
      ..setEfficiency(38);
    await _page(d, 'apex-panel-dot-2');
  },
  'charging fast, hyper, limit set': (d) async {
    d.vehicle
      ..setBattery(42)
      ..setCharging(true)
      ..setHyperCharger(true)
      ..setChargeLimit(80);
  },
  'charging at home, 87 %': (d) async {
    d.vehicle
      ..setBattery(87)
      ..setCharging(true);
  },
  'charged': (d) async {
    d.vehicle
      ..setBattery(100)
      ..setCharging(true);
  },
  'charging, range by mode with My Mode': (d) async {
    d.vehicle
      ..setCustomRideSetUp(true)
      ..setCharging(true);
    await _page(d, 'apex-charge-panel-dot-1');
  },
  'charging, history page': (d) async {
    d.vehicle.setCharging(true);
    await _page(d, 'apex-charge-panel-dot-2');
  },
};

void main() {
  setUpAll(loadDashFonts);

  test('every registered theme has its regions and taps listed', () {
    for (final t in themeRegistry) {
      expect(regionsFor, contains(t.id));
      expect(tapsFor, contains(t.id));
    }
  });

  for (final theme in themeRegistry) {
    final regions = regionsFor[theme.id] ?? const <String>[];
    final taps = tapsFor[theme.id] ?? const {};
    for (final profile in profiles) {
      for (final MapEntry(key: name, value: scene) in scenes.entries) {
        if (themeOnly[name] case final only? when only != theme.id) continue;
        testWidgets('${theme.id}: $name at ${profile.name}', (tester) async {
          final d = await Dash.boot(tester, profile, theme: theme);
          await scene(d);
          await d.settle();
          await tester.pump(const Duration(seconds: 2));
          await d.settle();

          expect(tester.takeException(), isNull);
          // The open control panel lies over the widget panel on purpose, and
          // the open mode picker over the battery panel.
          final open = d.container.read(controlPanelOpenProvider);
          final picker = d.container.read(modePickerOpenProvider);
          expect(
            d.overlaps(regions.where((r) =>
                !(open && (r.startsWith('dot-') || r.startsWith('range') || r == 'battery-ring' || r == 'apex-power')) &&
                !(picker && (r.startsWith('apex-panel-dot') || ['apex-soc', 'apex-range', 'apex-clock'].contains(r))))),
            isEmpty,
          );
          expect(d.offCanvas([...regions, ...taps.keys].where((id) => open || !id.startsWith('ctl-') || id == 'ctl-handle')), isEmpty);
          expect(d.textUnder(DashType.floor), isEmpty);
          for (final MapEntry(key: id, value: (w, h)) in taps.entries) {
            final r = d.rect(id);
            if (r == null) continue;
            expect(r.width, greaterThanOrEqualTo(w - 1), reason: '$id width');
            expect(r.height, greaterThanOrEqualTo(h - 1), reason: '$id height');
          }
        });
      }
    }
  }
}
