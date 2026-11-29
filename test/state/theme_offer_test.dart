import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/theme_offer.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:opendash/themes/engine/theme_api.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> boot(WidgetTester tester, {bool unlock = true}) async {
  tester.view.physicalSize = const Size(1280, 768);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
  final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
  await tester.pump(const Duration(seconds: 3));
  if (unlock) {
    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.ready);
    await tester.pump(const Duration(seconds: 6));
  }
  return c;
}

final card = find.byKey(const ValueKey('theme-offer-card'));

void main() {
  Future<void> prefs(Map<String, Object> v) async {
    SharedPreferences.setMockInitialValues(v);
    await PrefsService.init();
    ThemeOffer.decideSeen();
  }

  setUp(AnalyticsLogger.instance.resetForTest);
  tearDown(PrefsService.resetForTest);

  test('every install, fresh or updated, knows only Classic: a fresh one meets Apex too', () async {
    await prefs({PrefsKeys.usagePingCounted: true});
    expect(PrefsService.getString(PrefsKeys.themeSeen, ''), 'classic');
    await prefs({});
    expect(PrefsService.getString(PrefsKeys.themeSeen, ''), 'classic');
  });

  testWidgets('a fresh install gets the card at its first calm stop, after setup', (tester) async {
    await prefs({});
    final c = await boot(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(themeOfferProvider), 'apex');
    expect(card, findsOneWidget);
  });

  testWidgets('not on the lock screen, not on the move; at a stop once, and Not now is final', (tester) async {
    await prefs({PrefsKeys.usagePingCounted: true});
    final c = await boot(tester, unlock: false);
    expect(card, findsNothing);
    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.ready)
      ..setSideStand(false)
      ..setSpeed(20);
    await tester.pump(const Duration(seconds: 6));
    expect(card, findsNothing);
    c.read(vehicleProvider.notifier).setSpeed(0);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('theme-offer-not-now')));
    await tester.pump();
    expect(card, findsNothing);
    expect(AnalyticsLogger.instance.recent('theme', 'offered').single['data'], {'theme': 'apex', 'answer': 'not_now'});
    expect(c.read(themeDotProvider), isTrue);
    expect(c.read(themeOfferProvider), isNull);

    // Opening Settings on Display, where the themes are, clears the dot.
    c.read(settingsScreenOpenProvider.notifier).open();
    c.read(settingsSectionProvider.notifier).set(SettingsSection.display);
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.read(themeDotProvider), isFalse);
  });

  testWidgets('only on the dash: not over Settings', (tester) async {
    await prefs({PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    c.read(settingsScreenOpenProvider.notifier).open();
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
    c.read(settingsScreenOpenProvider.notifier).close();
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsOneWidget);
  });

  testWidgets('Try it starts the trial; nothing stored yet', (tester) async {
    await prefs({PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    await tester.tap(find.byKey(const ValueKey('theme-offer-try')));
    await tester.pump();
    expect(c.read(themeTrialProvider)?.to, 'apex');
    expect(card, findsNothing);
  });

  testWidgets('after Keep, the guide lists exactly what moved, and Got it closes it', (tester) async {
    await prefs({PrefsKeys.themeSeen: 'classic,apex'});
    final c = await boot(tester);
    c.read(themeTrialProvider.notifier).start('apex', source: 'test');
    c.read(themeTrialProvider.notifier).keep();
    await tester.pump();
    final guide = c.read(themeGuideProvider)!;
    final apex = themeById('apex').host;
    expect(guide.hints, [for (final ch in apex.changesFrom(const HostChoices())) hintFor(ch, apex)]);
    expect(guide.hints, hasLength(3));
    expect(find.byKey(const ValueKey('theme-guide')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('theme-guide-done')));
    await tester.pump();
    expect(c.read(themeGuideProvider), isNull);
    expect(AnalyticsLogger.instance.recent('theme', 'guide').single['data'], {
      'theme': 'apex',
      'changes': ['quickControls', 'appsEntry', 'nav'],
      'replay': false,
    });
  });

  test('the guide for a theme whose choices match says nothing', () {
    expect(const HostChoices().changesFrom(const HostChoices()), isEmpty);
  });
}
