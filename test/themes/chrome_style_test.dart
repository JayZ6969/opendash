// Core's chrome (the alert banner, toasts, the overlay toolbar's title) in
// a theme's ChromeStyle: the theme sets the family and the caps; the words,
// sizes, colours and floors stay core's. Over a ride with every theme,
// light and dark, the banner and toast are in safety_on_top_test.dart and
// the conformance scenes.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/themes/apex/apex_parts.dart' show ApexType;
import 'package:opendash/themes/apex/apex_theme.dart';
import 'package:opendash/themes/classic/classic_theme.dart';
import 'package:opendash/themes/engine/theme_api.dart';

import '../conformance/support.dart';

const _panel = DisplayProfile('1280x768', Size(1280, 768), 160);

Text _text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key)));

Future<Dash> _alert(WidgetTester tester, DashSkin theme) async {
  final d = await Dash.boot(tester, _panel, theme: theme);
  d.vehicle
    ..setVehicleState(VehicleState.ready)
    ..setSideStand(false)
    ..setSpeed(40)
    ..setFault(true)
    ..setFaultCode('P0A1F');
  await d.settle();
  await tester.pump(const Duration(milliseconds: 300));
  return d;
}

void main() {
  setUpAll(loadDashFonts);

  test('Classic keeps core\'s chrome; Apex sets Barlow capitals', () {
    expect(const ClassicTheme().host.chrome.fontFamily, isNull);
    expect(const ClassicTheme().host.chrome.upperCase, isFalse);
    expect(const ApexTheme().host.chrome.fontFamily, ApexType.family);
    expect(const ApexTheme().host.chrome.upperCase, isTrue);
  });

  testWidgets('Classic: the banner in Archivo, as written', (tester) async {
    await _alert(tester, const ClassicTheme());
    final title = _text(tester, 'alert-title');
    expect(title.style!.fontFamily, DashText.family);
    expect(title.data, isNot(title.data!.toUpperCase()));
  });

  testWidgets('Apex: the banner title in Barlow capitals, its instruction in Barlow as written, at the riding floor', (tester) async {
    await _alert(tester, const ApexTheme());
    final title = _text(tester, 'alert-title');
    expect(title.style!.fontFamily, ApexType.family);
    expect(title.data, title.data!.toUpperCase());
    final body = _text(tester, 'alert-body');
    expect(body.style!.fontFamily, ApexType.family);
    expect(body.style!.fontSize, greaterThanOrEqualTo(DashType.ridingValue));
    expect(body.data, isNot(body.data!.toUpperCase()), reason: 'a sentence keeps its case');
  });

  testWidgets('Apex: a toast in Barlow at the riding floor, and the toolbar title in capitals', (tester) async {
    final d = await Dash.boot(tester, _panel, theme: const ApexTheme());
    d.vehicle.setBtConnected(true);
    await d.settle();
    final toast = _text(tester, 'toast-text');
    expect(toast.style!.fontFamily, ApexType.family);
    expect(toast.style!.fontSize, greaterThanOrEqualTo(DashType.ridingValue));
    await tester.pump(const Duration(seconds: 5));
    d.container.read(settingsScreenOpenProvider.notifier).open();
    await d.settle();
    final title = _text(tester, 'toolbar-title');
    expect(title.style!.fontFamily, ApexType.family);
    expect(title.data, 'SETTINGS');
  });
}
