import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/theme_handoff.dart';
import 'package:opendash/state/theme_offer.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:shared_preferences/shared_preferences.dart';

String handoff(String theme, {int v = 1}) => jsonEncode({'v': v, 'theme': theme, 'from': 'companion'});

String storedTheme() => jsonDecode(PrefsService.getString(PrefsKeys.themeChoice, '{}'))['theme'] as String? ?? 'classic';

List<Map<String, Object?>> logged() => [
      for (final e in AnalyticsLogger.instance.recent('theme', 'handoff')) e['data']! as Map<String, Object?>,
    ];

void main() {
  late MockPlatformService platform;

  Future<ProviderContainer> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [platformServiceProvider.overrideWithValue(platform)],
      child: const OpenDashApp(),
    ));
    final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 3));
    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.ready);
    await tester.pump(const Duration(seconds: 6));
    return c;
  }

  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
    ThemeOffer.decideSeen();
    platform = MockPlatformService();
  });
  tearDown(PrefsService.resetForTest);

  testWidgets('Apex picked on the phone is kept at start, acknowledged, and no card offers it again', (tester) async {
    platform.themePending = handoff('apex');
    final c = await boot(tester);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(c.read(activeSkinProvider).id, 'apex');
    expect(storedTheme(), 'apex');
    expect(platform.themePending, isNull);
    expect(platform.themePendingCleared, 1);
    expect(PrefsService.getString(PrefsKeys.themeSeen, '').split(','), contains('apex'));
    expect(c.read(themeOfferProvider), isNull);
    expect(find.byKey(const ValueKey('theme-offer-card')), findsNothing);
    expect(logged(), [
      {'theme': 'apex', 'applied': true, 'reason': 'kept'},
    ]);
  });

  testWidgets('Classic picked on the phone still settles the offer: the rider saw Apex beside it', (tester) async {
    platform.themePending = handoff('classic');
    final c = await boot(tester);
    expect(c.read(storedThemeIdProvider), 'classic');
    expect(c.read(themeOfferProvider), isNull);
    expect(logged().single, {'theme': 'classic', 'applied': true, 'reason': 'kept'});
  });

  testWidgets('an unknown theme id is ignored, logged and acknowledged', (tester) async {
    platform.themePending = handoff('neon');
    final c = await boot(tester);
    expect(c.read(storedThemeIdProvider), 'classic');
    expect(storedTheme(), 'classic');
    expect(platform.themePending, isNull);
    expect(logged().single, {'theme': 'neon', 'applied': false, 'reason': 'unknown_theme'});
    expect(c.read(themeOfferProvider), 'apex');
  });

  testWidgets('a payload of another version, or none that reads, is ignored and acknowledged', (tester) async {
    platform.themePending = handoff('apex', v: 2);
    final c = await boot(tester);
    expect(c.read(storedThemeIdProvider), 'classic');
    expect(platform.themePending, isNull);
    expect(logged().single, {'theme': null, 'applied': false, 'reason': 'unreadable'});
    platform.themePending = '{not json';
    await tester.pump(ThemeHandoff.lookEvery);
    expect(platform.themePending, isNull);
    expect(logged().last['reason'], 'unreadable');
  });

  testWidgets('one that arrives after start (a first install) is picked up', (tester) async {
    final c = await boot(tester);
    platform.themePending = handoff('apex');
    await tester.pump(ThemeHandoff.lookEvery);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(platform.themePending, isNull);
  });

  testWidgets('the answer for the companion says the theme now in use, so it shows it', (tester) async {
    final c = await boot(tester);
    platform.themePending = handoff('apex');
    await tester.pump(ThemeHandoff.lookEvery);
    expect(c.read(storedThemeIdProvider), 'apex');
    final answer = jsonDecode(platform.published.last) as Map<String, Object?>;
    expect(((answer['usage']! as Map)['payload']! as Map)['theme'], 'apex');
  });

  testWidgets('a theme the rider kept on the scooter since start is not overridden', (tester) async {
    final c = await boot(tester);
    expect(c.read(themeTrialProvider.notifier).start('apex', source: 'test'), isTrue);
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    platform.themePending = handoff('classic');
    await tester.pump(ThemeHandoff.lookEvery);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(storedTheme(), 'apex');
    expect(platform.themePending, isNull);
    expect(logged().single, {'theme': 'classic', 'applied': false, 'reason': 'rider_chose'});
  });

  testWidgets('a running trial is ended first, so the dash does not flash the trial theme over the handoff', (tester) async {
    final c = await boot(tester);
    expect(c.read(themeTrialProvider.notifier).start('apex', source: 'test'), isTrue);
    await tester.pump();
    platform.themePending = handoff('apex');
    await tester.pump(ThemeHandoff.lookEvery);
    expect(c.read(themeTrialProvider), isNull);
    expect(find.byKey(const ValueKey('theme-trial-bar')), findsNothing);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(AnalyticsLogger.instance.recent('theme', 'reverted').last['data'], {'theme': 'apex', 'reason': 'companion'});
    expect(logged().single, {'theme': 'apex', 'applied': true, 'reason': 'kept'});
  });

  testWidgets('looking stops after a while: the phone writes only right after starting OpenDash', (tester) async {
    final c = await boot(tester);
    await tester.pump(ThemeHandoff.lookFor);
    platform.themePending = handoff('apex');
    await tester.pump(ThemeHandoff.lookEvery * 2);
    expect(c.read(storedThemeIdProvider), 'classic');
    expect(platform.themePending, isNotNull);
  });
}
