import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/ota_state.dart';
import 'package:opendash/state/theme_choice.dart';
import 'package:opendash/themes/registry.dart';
import 'package:opendash/state/theme_handoff.dart';
import 'package:opendash/state/theme_offer.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/accepted_terms.dart';

String handoff(String theme, {int v = 1}) => jsonEncode({'v': v, 'theme': theme, 'from': 'companion'});

String storedTheme() => jsonDecode(PrefsService.getString(PrefsKeys.themeChoice, '{}'))['theme'] as String? ?? 'classic';

List<Map<String, Object?>> logged() => [
      for (final e in AnalyticsLogger.instance.recent('theme', 'handoff')) e['data']! as Map<String, Object?>,
    ];

void main() {
  late MockPlatformService platform;

  Future<ProviderContainer> boot(WidgetTester tester, {List<Map<String, Object?>>? themes}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        platformServiceProvider.overrideWithValue(platform),
        if (themes != null) catalogThemesProvider.overrideWithValue(themes),
      ],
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
    SharedPreferences.setMockInitialValues({...acceptedTerms});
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

  group('the catalogue decides what the phone may hand over', () {
    const apexBeta = [
      {'id': 'apex', 'name': 'Apex', 'channel': 'beta', 'minOpenDash': 40001},
    ];
    List<Object?> refused() => [for (final e in AnalyticsLogger.instance.recent('theme', 'refused')) e['data']];

    testWidgets('a beta theme handed to a stable rider is refused, logged and acknowledged', (tester) async {
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: apexBeta);
      expect(c.read(storedThemeIdProvider), 'classic');
      expect(platform.themePending, isNull);
      expect(refused(), [
        {'theme': 'apex', 'reason': 'channel'},
      ]);
      expect(logged().single, {'theme': 'apex', 'applied': false, 'reason': 'channel'});
    });

    testWidgets('a beta theme sent with the beta channel on install is applied: the channel is taken first', (tester) async {
      platform.channelPending = jsonEncode({'v': 1, 'beta': true, 'from': 'companion'});
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: apexBeta);
      expect(c.read(betaChannelProvider), isTrue);
      expect(c.read(storedThemeIdProvider), 'apex');
      expect(refused(), isEmpty);
      expect(logged().single, {'theme': 'apex', 'applied': true, 'reason': 'kept'});
    });

    testWidgets('the same pair arriving after start (a first install) is applied too', (tester) async {
      final c = await boot(tester, themes: apexBeta);
      platform.channelPending = jsonEncode({'v': 1, 'beta': true, 'from': 'companion'});
      platform.themePending = handoff('apex');
      await tester.pump(ThemeHandoff.lookEvery);
      expect(c.read(betaChannelProvider), isTrue);
      expect(c.read(storedThemeIdProvider), 'apex');
      expect(refused(), isEmpty);
    });

    testWidgets('a theme on a channel this build does not know is refused, as off the channel', (tester) async {
      PrefsService.setBool(PrefsKeys.updateBeta, true);
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: const [
        {'id': 'apex', 'name': 'Apex', 'channel': 'nightly'},
      ]);
      expect(c.read(storedThemeIdProvider), 'classic');
      expect(refused(), [
        {'theme': 'apex', 'reason': 'channel'},
      ]);
    });

    testWidgets('a theme for a newer OpenDash is refused', (tester) async {
      BuildInfo.number = 40000;
      addTearDown(() => BuildInfo.number = null);
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: const [
        {'id': 'apex', 'name': 'Apex', 'minOpenDash': 40001},
      ]);
      expect(c.read(storedThemeIdProvider), 'classic');
      expect(refused(), [
        {'theme': 'apex', 'reason': 'build'},
      ]);
    });

    testWidgets('a withdrawn theme is refused', (tester) async {
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: const [
        {'id': 'apex', 'name': 'Apex', 'withdrawn': true},
      ]);
      expect(c.read(storedThemeIdProvider), 'classic');
      expect(refused(), [
        {'theme': 'apex', 'reason': 'withdrawn'},
      ]);
    });

    testWidgets('one naming the current theme is not refused, though it is off the channel now', (tester) async {
      ThemeChoice.defaultsFor(themeById('apex')).save();
      platform.themePending = handoff('apex');
      final c = await boot(tester, themes: apexBeta);
      expect(c.read(storedThemeIdProvider), 'apex');
      expect(refused(), isEmpty);
      expect(logged().single['applied'], isTrue);
    });

    testWidgets('Classic kept from the phone marks seen only what the rider could pick: a beta theme is still new on joining beta', (tester) async {
      platform.themePending = handoff('classic');
      final c = await boot(tester, themes: apexBeta);
      expect(c.read(storedThemeIdProvider), 'classic');
      expect(PrefsService.getString(PrefsKeys.themeSeen, '').split(','), isNot(contains('apex')));
      c.read(otaProvider.notifier).setBeta(true);
      expect(c.read(themeOfferProvider), 'apex');
    });
  });
}
