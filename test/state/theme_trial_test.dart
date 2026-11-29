import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:opendash/state/usage_ping.dart';
import 'package:opendash/theme/dash_theme.dart';
import 'package:opendash/themes/apex/apex_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
  final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
  await tester.pump(const Duration(seconds: 3));
  c.read(vehicleProvider.notifier)
    ..setLocked(false)
    ..setVehicleState(VehicleState.ready);
  await tester.pump(const Duration(seconds: 6));
  return c;
}

String storedTheme() => jsonDecode(PrefsService.getString(PrefsKeys.themeChoice, '{}'))['theme'] as String;

Map<String, Object?> lastReverted() => AnalyticsLogger.instance.recent('theme', 'reverted').last['data']! as Map<String, Object?>;

void main() {
  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  testWidgets('no answer goes back after 15 s, and nothing was stored', (tester) async {
    final c = await boot(tester);
    c.read(themeProvider.notifier).setTheme(DashTheme.ember);
    expect(c.read(themeTrialProvider.notifier).start('apex', source: 'test'), isTrue);
    await tester.pump();
    expect(c.read(activeSkinProvider).id, 'apex');
    expect(c.read(shownThemeProvider), ApexTheme.night);
    expect(find.byKey(const ValueKey('theme-trial-bar')), findsOneWidget);
    await tester.pump(const Duration(seconds: 14));
    expect(c.read(activeSkinProvider).id, 'apex');
    await tester.pump(const Duration(seconds: 2));
    expect(c.read(activeSkinProvider).id, 'classic');
    expect(c.read(shownThemeProvider), DashTheme.ember);
    expect(storedTheme(), 'classic');
    expect(lastReverted(), {'theme': 'apex', 'reason': 'timeout'});
  });

  testWidgets('setting off goes back at once', (tester) async {
    final c = await boot(tester);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    c.read(vehicleProvider.notifier)
      ..setSideStand(false)
      ..setSpeed(4);
    await tester.pump();
    expect(c.read(themeTrialProvider), isNull);
    expect(c.read(activeSkinProvider).id, 'classic');
    expect(lastReverted()['reason'], 'moving');
  });

  testWidgets('locking goes back at once', (tester) async {
    final c = await boot(tester);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    c.read(vehicleProvider.notifier).setLocked(true);
    await tester.pump();
    expect(c.read(themeTrialProvider), isNull);
    expect(lastReverted()['reason'], 'locked');
  });

  testWidgets('a trial cannot start on the move', (tester) async {
    final c = await boot(tester);
    c.read(vehicleProvider.notifier)
      ..setSideStand(false)
      ..setSpeed(20);
    await tester.pump();
    expect(c.read(themeTrialProvider.notifier).start('apex', source: 'test'), isFalse);
    expect(c.read(activeSkinProvider).id, 'classic');
  });

  testWidgets('Keep stores it; it survives a restart; going back to Classic finds the palette as it was', (tester) async {
    final c = await boot(tester);
    c.read(themeProvider.notifier).setTheme(DashTheme.neonPulse);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('theme-trial-keep')));
    await tester.pump();
    expect(storedTheme(), 'apex');
    expect(c.read(activeSkinProvider).id, 'apex');
    expect(c.read(themeProvider), ApexTheme.night);
    expect(AnalyticsLogger.instance.recent('theme', 'kept').single['data'], {'theme': 'apex', 'from': 'classic'});

    final again = ProviderContainer();
    addTearDown(again.dispose);
    expect(again.read(activeSkinProvider).id, 'apex');
    expect(again.read(shownThemeProvider), ApexTheme.night);

    c.read(themeTrialProvider.notifier).start('classic', source: 'test');
    await tester.pump();
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    expect(c.read(themeProvider), DashTheme.neonPulse);
  });

  testWidgets('Apex is light by day and dark at night, as Classic is', (tester) async {
    final c = await boot(tester);
    final auto = c.read(autoThemeProvider.notifier);
    auto.evaluate(const TimeOfDay(hour: 21, minute: 0));
    await tester.pump();
    expect(c.read(themeProvider).isLight, isFalse);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.night);
    expect(c.read(dayNightStylesProvider), (day: ApexTheme.day, night: ApexTheme.night));
    auto.evaluate(const TimeOfDay(hour: 9, minute: 0));
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.day);
    expect(c.read(shownThemeProvider), ApexTheme.day);
    auto.evaluate(const TimeOfDay(hour: 21, minute: 0));
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.night);
    auto.evaluate(const TimeOfDay(hour: 9, minute: 0));
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.day);
  });

  testWidgets('by day a trial and a Keep show Apex light, not Apex at night', (tester) async {
    final c = await boot(tester);
    expect(c.read(themeProvider).isLight, isTrue, reason: 'a fresh install starts on Light');
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    await tester.pump();
    expect(c.read(shownThemeProvider), ApexTheme.day);
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.day);
    expect(c.read(shownThemeProvider), ApexTheme.day);
    expect(c.read(dayNightStylesProvider), (day: ApexTheme.day, night: ApexTheme.night));
  });

  testWidgets('Apex kept before it had a day palette reads its day palette now', (tester) async {
    SharedPreferences.setMockInitialValues({
      PrefsKeys.themeChoice: jsonEncode({
        'v': 1,
        'theme': 'apex',
        'palette': 'apex',
        'day': null,
        'night': 'apex',
        'overrides': {'accents': {}},
        'others': {
          'classic': {'v': 1, 'theme': 'classic', 'palette': 'light', 'day': 'light', 'night': 'dark', 'overrides': {'accents': {}}},
        },
      }),
    });
    await PrefsService.init();
    final c = await boot(tester);
    expect(c.read(dayNightStylesProvider), (day: ApexTheme.day, night: ApexTheme.night));
    c.read(autoThemeProvider.notifier).evaluate(const TimeOfDay(hour: 9, minute: 0));
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.day);
  });

  testWidgets('on the charger by day Apex wears its night palette, as Classic does', (tester) async {
    final c = await boot(tester);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    expect(c.read(themeProvider), ApexTheme.day);
    c.read(vehicleProvider.notifier)
      ..setBattery(42)
      ..setCharging(true);
    await tester.pump(const Duration(seconds: 2));
    expect(c.read(shownThemeProvider), ApexTheme.night);
  });

  testWidgets('the weekly count names the kept theme, never one on trial', (tester) async {
    final c = await boot(tester);
    String sent() => (c.read(usagePingProvider.notifier).companionConfig()['payload']! as Map)['theme'] as String;
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    await tester.pump();
    expect(sent(), 'classic');
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    expect(sent(), 'apex');
  });
}
