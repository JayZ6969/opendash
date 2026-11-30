import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/theme/dash_theme.dart';

import 'timeline.dart';

/// A short vertical walkthrough of the theme work shipped after 0.3.9.
/// Fresh scenes and captions for the 0.4.0 theme walkthrough.
final themeUpdateReelTimeline = <Scene>[
  const Scene(
    'theme-intro',
    5 * beat,
    kind: SceneKind.titleCard,
    kicker: 'OpenDash 0.4.0',
    title: 'A new look\nfor your ride',
    titleSize: 94,
    subtitle: 'A quick tour of the theme update',
    dashOpacity: 0,
    fadeFromBlack: true,
  ),
  Scene(
    'theme-apex',
    6 * beat,
    title: 'Meet Apex',
    subtitle: 'A second dashboard theme, built for the ride',
    enter: (d) async {
      d.container.read(storedThemeIdProvider.notifier).set('apex');
      d.theme(DashTheme.dark);
      await d.ride(mode: DriveMode.sport);
    },
    tick: (d, t) => d.drive(45 + 8 * t, 3 + t * .4),
  ),
  Scene(
    'apex-styles',
    9 * beat,
    title: 'Apex, your way',
    subtitle: 'Choose the dark face or Apex Light',
    enter: (d) async {
      d.container.read(storedThemeIdProvider.notifier).set('apex');
      d.theme(DashTheme.dark);
      await d.ride(mode: DriveMode.sport);
    },
    tick: (d, t) {
      final light = t >= 4.5 * beat;
      if (d.container.read(shownThemeProvider).isLight != light) {
        d.theme(light ? DashTheme.light : DashTheme.dark);
      }
      d.clearToast();
      d.drive(54 + 2 * t, 3.2);
    },
  ),
  Scene(
    'theme-preview',
    7 * beat,
    title: 'Preview before you decide',
    subtitle: 'See it live. Try it for 30 seconds. Keep it or switch back.',
    enter: (d) async {
      d.container.read(storedThemeIdProvider.notifier).set('apex');
      d.theme(DashTheme.dark);
      await d.ride(mode: DriveMode.sport);
    },
    tick: (d, t) => d.drive(48 + 6 * t, 3.1),
  ),
  sceneById('themes').recut(
    6 * beat,
    title: 'Light by day, dark by night',
    subtitle: 'Auto theme follows the time of day',
  ),
  sceneById('modes').recut(
    5 * beat,
    title: 'Colour follows your mode',
    subtitle: 'Eco, Normal, Sport and Hyper each feel distinct',
  ),
  sceneById('performance').recut(
    8 * beat,
    title: 'More than a new face',
    subtitle: 'Performance, Today and charge history pages',
  ),
  sceneById('charging').recut(
    7 * beat,
    title: 'A matching charging view',
    subtitle: 'Power, energy added and time to full',
  ),
  Scene(
    'theme-quick-controls',
    5 * beat,
    title: 'Quick controls, where you expect',
    subtitle: 'Apex from the top-right. Classic from the top.',
    enter: (d) async {
      d.theme(DashTheme.dark);
      await d.parked();
      d.container.read(controlPanelOpenProvider.notifier).open();
      await d.settle();
    },
  ),
  const Scene('theme-end', 6 * beat, kind: SceneKind.endCard, dashOpacity: 0),
];
