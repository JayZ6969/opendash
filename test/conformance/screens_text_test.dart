import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/screens/diagnostics/diagnostics_screen.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/crash_recovery.dart';
import 'package:opendash/state/media_state.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/theme/typography.dart';

import 'support.dart';

/// Every screen behind the dashboard, on both panels: it lays out without
/// an overflow and draws no text under the floor.
final screens = <String, Future<void> Function(Dash d)>{
  for (final section in SettingsSection.values)
    'Settings, ${section.label}': (d) async {
      d.container.read(settingsScreenOpenProvider.notifier).open();
      await d.settle();
      d.container.read(settingsSectionProvider.notifier).set(section);
    },
  'Apps': (d) async => d.container.read(appLauncherOpenProvider.notifier).open(),
  for (final tab in DiagTab.values)
    'Diagnostics, ${tab.name}': (d) async {
      d.container.read(diagTabProvider.notifier).set(tab);
      d.container.read(diagnosticsOpenProvider.notifier).open();
    },
  'Bluetooth': (d) async => d.container.read(btScreenOpenProvider.notifier).open(),
  'Touch test': (d) async {
    d.container.read(settingsScreenOpenProvider.notifier).open();
    await d.settle();
    d.container.read(touchTestOpenProvider.notifier).open();
  },
  'Charging': (d) async => d.vehicle.setCharging(true),
  'Locked': (d) async => d.vehicle.setLocked(true),
};

void main() {
  setUpAll(loadDashFonts);

  for (final profile in profiles) {
    for (final MapEntry(key: name, value: open) in screens.entries) {
      testWidgets('$name at ${profile.name}', (tester) async {
        final d = await Dash.boot(tester, profile);
        await open(d);
        await d.settle();
        await tester.pump(const Duration(seconds: 2));
        await d.settle();
        expect(tester.takeException(), isNull);
        expect(d.textUnder(DashType.floor), isEmpty);
      });
    }
  }
}
