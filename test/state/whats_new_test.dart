import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/constants.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/release_notes.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/screens/diagnostics/diagnostics_screen.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/crash_recovery.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/theme_offer.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:opendash/state/whats_new.dart';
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

final card = find.byKey(const ValueKey('whats-new-card'));
final list = find.byKey(const ValueKey('whats-new-list'));
final offerCard = find.byKey(const ValueKey('theme-offer-card'));

Map<String, Object?> last(String evt) => AnalyticsLogger.instance.recent('whats_new', evt).last['data']! as Map<String, Object?>;

int indexOf(String id) => notesFor(appVersion)!.items.indexWhere((n) => n.id == id);

void main() {
  /// As at start: what's new decides before the theme offer does.
  Future<void> prefs(Map<String, Object> v) async {
    SharedPreferences.setMockInitialValues(v);
    await PrefsService.init();
    final first = WhatsNew.firstStart();
    WhatsNew.decideSeen();
    ThemeOffer.decideSeen(firstStart: first);
  }

  setUp(AnalyticsLogger.instance.resetForTest);
  tearDown(PrefsService.resetForTest);

  test('an install that ran before has seen no notes; a fresh one has seen this version', () async {
    await prefs({PrefsKeys.usagePingCounted: true});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), '0');
    await prefs({PrefsKeys.themeSeen: 'classic'});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), '0');
    await prefs({});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), appVersion);
    await prefs({PrefsKeys.whatsNewSeen: '0.3.9', PrefsKeys.usagePingCounted: true});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), '0.3.9');
  });

  testWidgets('a fresh install gets no notes (nothing was updated), but the theme card', (tester) async {
    await prefs({});
    await boot(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
    expect(offerCard, findsOneWidget);
  });

  testWidgets('a version already seen gets no card', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: appVersion, PrefsKeys.usagePingCounted: true});
    await boot(tester);
    expect(card, findsNothing);
  });

  testWidgets('after an update: not locked, not on the move; at a stop once, in place of the theme card', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0.3.9', PrefsKeys.usagePingCounted: true});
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
    expect(offerCard, findsNothing);
    expect(find.text('Updated to $appVersion'), findsOneWidget);
    expect(last('shown'), {'version': appVersion, 'via': 'card'});

    await tester.tap(find.byKey(const ValueKey('whats-new-dismiss')));
    await tester.pump();
    expect(card, findsNothing);
    expect(last('dismissed'), {'version': appVersion, 'via': 'card'});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), appVersion);
    // The theme it carried is answered as the card's Not now would: the
    // dot on Settings → Display, and no second card.
    expect(AnalyticsLogger.instance.recent('theme', 'offered').single['data'], {'theme': 'apex', 'answer': 'not_now'});
    expect(c.read(themeDotProvider), isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(offerCard, findsNothing);
  });

  testWidgets('the list closes at a lock and the card comes back at the next stop', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    await tester.tap(find.byKey(const ValueKey('whats-new-open')));
    await tester.pump();
    expect(list, findsOneWidget);
    expect(card, findsNothing);
    expect(last('shown'), {'version': appVersion, 'via': 'list'});

    c.read(vehicleProvider.notifier).setLocked(true);
    await tester.pump(const Duration(seconds: 1));
    expect(list, findsNothing);
    expect(c.read(whatsNewListProvider), isNull);
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), '0');

    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.ready);
    await tester.pump(const Duration(seconds: 6));
    expect(card, findsOneWidget);
  });

  testWidgets('riding off closes the list, and it is not lost', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump();
    expect(list, findsOneWidget);
    c.read(vehicleProvider.notifier)
      ..setSideStand(false)
      ..setSpeed(15);
    await tester.pump(const Duration(seconds: 1));
    expect(list, findsNothing);
    expect(card, findsNothing);
    expect(c.read(whatsNewPendingProvider), isNotNull);
  });

  testWidgets('nothing is opened over the lock screen', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester, unlock: false);
    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump();
    expect(c.read(whatsNewListProvider), isNull);
    expect(list, findsNothing);
  });

  testWidgets('the themes line opens the Apex trial', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    await tester.tap(find.byKey(const ValueKey('whats-new-open')));
    await tester.pump();
    final i = indexOf('themes');
    expect(find.descendant(of: find.byKey(ValueKey('whats-new-show-$i')), matching: find.text('Try Apex')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('whats-new-show-$i')));
    await tester.pump();
    expect(c.read(themeTrialProvider)?.to, 'apex');
    expect(list, findsNothing);
    expect(card, findsNothing);
    expect(last('action'), {'version': appVersion, 'item': 'themes'});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), appVersion);
    expect(AnalyticsLogger.instance.recent('theme', 'offered').single['data'], {'theme': 'apex', 'answer': 'try'});
    expect(AnalyticsLogger.instance.recent('theme', 'trial').last['data'], containsPair('source', 'whats_new'));
  });

  testWidgets('each line wears its kind as a word, and the card counts them', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    final items = notesFor(appVersion)!.items;
    int count(NoteKind k) => items.where((n) => n.kind == k).length;
    for (final k in NoteKind.values) {
      if (count(k) == 0) continue;
      expect(find.descendant(of: card, matching: find.text('${count(k)} ${k.word}')), findsOneWidget, reason: k.word);
    }
    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump();
    for (final (i, n) in items.indexed) {
      final tag = find.byKey(ValueKey('whats-new-kind-$i'));
      expect(find.descendant(of: tag, matching: find.text(n.kind.word)), findsOneWidget, reason: n.id);
    }
  });

  testWidgets('a Show me opens its place: Settings section, Diagnostics tab', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: '0', PrefsKeys.usagePingCounted: true});
    final c = await boot(tester);
    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('whats-new-show-${indexOf('fixes')}')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.read(settingsScreenOpenProvider), isTrue);
    expect(c.read(settingsSectionProvider), SettingsSection.vehicleInfo);
    expect(last('action'), {'version': appVersion, 'item': 'fixes'});

    c.read(whatsNewListProvider.notifier).open(via: 'about');
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('whats-new-show-${indexOf('true-range')}')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.read(diagnosticsOpenProvider), isTrue);
    expect(c.read(diagTabProvider), DiagTab.battery);
  });

  testWidgets('Settings → About has a row that opens the same list, and Close keeps it seen', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: appVersion, PrefsKeys.themeSeen: 'classic,apex'});
    final c = await boot(tester);
    c.read(settingsScreenOpenProvider.notifier).open();
    await tester.pump(const Duration(milliseconds: 600));
    c.read(settingsSectionProvider.notifier).set(SettingsSection.about);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    final row = find.byKey(const ValueKey('about-whats-new'));
    expect(find.descendant(of: row, matching: find.text("What's new in $appVersion")), findsOneWidget);
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    expect(list, findsOneWidget);
    expect(last('shown'), {'version': appVersion, 'via': 'about'});
    await tester.tap(find.byKey(const ValueKey('whats-new-close')));
    await tester.pump();
    expect(list, findsNothing);
    expect(c.read(settingsScreenOpenProvider), isTrue);
    expect(last('dismissed'), {'version': appVersion, 'via': 'list'});
    expect(PrefsService.getString(PrefsKeys.whatsNewSeen, ''), appVersion);
  });

  testWidgets('an update with no new notes still gets the theme card', (tester) async {
    await prefs({PrefsKeys.whatsNewSeen: appVersion, PrefsKeys.usagePingCounted: true});
    await boot(tester);
    expect(card, findsNothing);
    expect(offerCard, findsOneWidget);
  });
}
