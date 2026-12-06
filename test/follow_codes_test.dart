import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/greeting_state.dart';
import 'package:opendash/state/qr_card.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/whats_new.dart';
import 'package:opendash/widgets/follow_codes.dart';
import 'package:opendash/widgets/overlays/qr_card_dialog.dart' show QrPainter;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/accepted_terms.dart';

/// "Follow updates": the project's pages as QR codes where the rider is
/// already reading about OpenDash, and nowhere else, never by itself.
void main() {
  Finder k(String id) => find.byKey(ValueKey(id));

  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({...acceptedTerms});
    await PrefsService.init();
  });
  tearDown(PrefsService.resetForTest);

  Future<ProviderContainer> start(WidgetTester tester, {Map<String, Object?>? links}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final doc = jsonDecode(File('test/fixtures/catalog/bundled.json').readAsStringSync()) as Map<String, Object?>;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        platformServiceProvider.overrideWithValue(MockPlatformService()),
        if (links != null) bundledCatalogProvider.overrideWithValue(jsonEncode({...doc, 'links': links})),
      ],
      child: const OpenDashApp(),
    ));
    await tester.pump();
    final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.parked);
    await tester.pump(GreetingNotifier.showFor + const Duration(seconds: 1));
    return c;
  }

  Future<void> openAbout(WidgetTester tester, ProviderContainer c) async {
    c.read(settingsScreenOpenProvider.notifier).open();
    await tester.pump(const Duration(milliseconds: 600));
    c.read(settingsSectionProvider.notifier).set(SettingsSection.help);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  List<Map<String, Object?>> shown() => [
        for (final e in AnalyticsLogger.instance.recent('follow', 'shown')) (e['data'] as Map).cast<String, Object?>(),
      ];

  testWidgets('nothing by itself: no code, no card, no log at start, unlock or a stop', (tester) async {
    final c = await start(tester);
    await tester.pump(const Duration(minutes: 5));
    expect(find.byType(FollowCodes), findsNothing);
    expect(c.read(qrCardProvider), isNull);
    expect(AnalyticsLogger.instance.recent('follow'), isEmpty);
  });

  testWidgets('Settings → About: both codes up as the page opens, with labels and handles, no tap; logged once per visit', (tester) async {
    final c = await start(tester);
    await openAbout(tester, c);
    expect(k('about-follow-title'), findsOneWidget);
    expect(find.text('Follow updates'), findsOneWidget);
    final text = tester.widget<Text>(k('about-follow-text')).data!;
    expect(text, contains('small community'));
    expect(text.toLowerCase(), isNot(anyOf(contains('one person'), contains('solo'), contains('alone'))));
    for (final name in ['instagram', 'youtube']) {
      expect(k('follow-about-$name-code'), findsOneWidget);
    }
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('@practical.overkill'), findsOneWidget);
    expect(find.text('@PracticalOverkill'), findsOneWidget);
    expect(tester.getSize(k('follow-about-youtube-code')).width, greaterThanOrEqualTo(120));
    expect(c.read(qrCardProvider), isNull, reason: 'shown inline, nothing opened');
    await tester.pump(const Duration(seconds: 10));
    expect(shown(), [{'from': 'about', 'codes': ['instagram', 'youtube']}], reason: 'once, not per frame');

    c.read(settingsSectionProvider.notifier).set(SettingsSection.display);
    await tester.pump(const Duration(milliseconds: 600));
    c.read(settingsSectionProvider.notifier).set(SettingsSection.help);
    await tester.pump(const Duration(milliseconds: 600));
    expect(shown(), hasLength(2), reason: 'a second visit');
  });

  testWidgets('What\'s new: its footer line with both codes, small and inline; logged once per visit', (tester) async {
    final c = await start(tester);
    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump(const Duration(milliseconds: 600));
    expect(k('whats-new-follow'), findsOneWidget);
    expect(find.text('Follow OpenDash: scan a code with your phone camera for news, ride videos and what is coming next.'), findsOneWidget);
    for (final name in ['instagram', 'youtube']) {
      final size = tester.getSize(k('follow-whats_new-$name-code'));
      expect(size.width, greaterThanOrEqualTo(120), reason: 'still scans from the dash');
      expect(k('follow-whats_new-$name-label'), findsOneWidget);
    }
    await tester.pump(const Duration(seconds: 5));
    expect(shown(), [{'from': 'whats_new', 'codes': ['instagram', 'youtube']}]);
  });

  testWidgets('the catalogue\'s links are the ones drawn', (tester) async {
    final c = await start(tester, links: {'youtube': 'https://www.youtube.com/@Elsewhere'});
    await openAbout(tester, c);
    expect(find.text('@Elsewhere'), findsOneWidget);
    expect(k('follow-about-instagram-code'), findsNothing);
    expect(shown().single['codes'], ['youtube']);
  });

  test('each code holds its address, at a module size a phone reads from the 7-inch glass', () {
    for (final url in kDefaultFollowLinks.values) {
      final p = FollowCodes.painter(url);
      expect(p.data, url);
      // The What's new code: 120 design px less its margins.
      final module = 120 * (1 - 2 * 0.08) / p.modules;
      expect(module * 0.12, greaterThanOrEqualTo(0.33), reason: 'mm per module: $url');
      expect(QrPainter(url).modules, p.modules);
    }
    expect(FollowCodes.handle('https://www.youtube.com/@PracticalOverkill'), '@PracticalOverkill');
    expect(FollowCodes.handle('https://www.instagram.com/practical.overkill/'), '@practical.overkill');
  });
}
