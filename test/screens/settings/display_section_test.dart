import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/screens/settings/sections/display_section.dart';
import 'package:opendash/screens/settings/settings_look.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/island_guide.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Display has an Island guide replay that starts it again', (tester) async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({PrefsKeys.islandGuide: 5});
    await PrefsService.init();
    addTearDown(PrefsService.resetForTest);
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: Material(child: SettingsLookScope(child: SingleChildScrollView(child: DisplaySection())))),
    ));
    await tester.pump();
    final c = ProviderScope.containerOf(tester.element(find.byType(DisplaySection)));
    expect(c.read(islandGuideProvider), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('settings-island-guide')));
    await tester.tap(find.byKey(const ValueKey('settings-island-guide')));
    await tester.pump();
    expect(PrefsService.getInt(PrefsKeys.islandGuide, 5), 0);
    expect(c.read(islandGuideProvider), GuideStep.tap);
    expect(AnalyticsLogger.instance.recent('island', 'guide').last['data'], {'step': 'tap', 'how': 'replay'});
    await tester.pump(const Duration(seconds: 5));
  });
}
