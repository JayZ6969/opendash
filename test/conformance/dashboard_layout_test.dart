import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/widget_panel_state.dart';
import 'package:opendash/theme/tokens.dart';
import 'package:opendash/theme/typography.dart';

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

typedef Scene = Future<void> Function(Dash d);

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
  'control panel open': (d) async {
    d.vehicle.setVehicleState(VehicleState.ready);
    d.container.read(controlPanelOpenProvider.notifier).open();
  },
};

void main() {
  setUpAll(loadDashFonts);

  for (final profile in profiles) {
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      testWidgets('$name at ${profile.name}', (tester) async {
        final d = await Dash.boot(tester, profile);
        await scene(d);
        await d.settle();
        await tester.pump(const Duration(seconds: 2));
        await d.settle();

        expect(tester.takeException(), isNull);
        // The open control panel lies over the widget panel on purpose.
        final open = d.container.read(controlPanelOpenProvider);
        expect(d.overlaps(open ? regions.where((r) => !r.startsWith('dot-') && !r.startsWith('range') && r != 'battery-ring') : regions), isEmpty);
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
