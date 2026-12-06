import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/platform_service.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/companion_setup.dart';
import 'package:opendash/state/firmware_state.dart';
import 'package:opendash/state/ota_state.dart';
import 'package:opendash/state/greeting_state.dart';
import 'package:opendash/state/passcode_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/accepted_terms.dart';

/// An update sent from the phone (`incoming/`): announced by a card at a
/// stop in Park, not only by a toast that a ride could miss.
void main() {
  late MockPlatformService platform;
  Finder k(String id) => find.byKey(ValueKey(id));
  final card = k('phone-update-card');

  void stage({int build = 130, String version = '0.3.0'}) {
    platform.incoming = jsonEncode({
      'version': version,
      'build': build,
      'apk': 'opendash-$version.apk',
      'sha256': 'c0ffee',
      'notes': '',
      'published': '2026-12-05',
      'manual': true,
    });
    platform.apkInfos[MockPlatformService.incomingCopyPathFor(build)] = ApkInfo(
      package: MockPlatformService.ownPackage,
      versionCode: build,
      versionName: version,
      signer: MockPlatformService.ownSigner,
    );
  }

  setUp(() async {
    AnalyticsLogger.instance.resetForTest();
    SharedPreferences.setMockInitialValues({...acceptedTerms});
    await PrefsService.init();
    BuildInfo.number = 100;
    platform = MockPlatformService();
  });
  tearDown(() {
    PrefsService.resetForTest();
    BuildInfo.number = null;
  });

  Future<ProviderContainer> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [platformServiceProvider.overrideWithValue(platform)],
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

  Future<void> leavePark(WidgetTester tester, ProviderContainer c) async {
    c.read(vehicleProvider.notifier).setVehicleState(VehicleState.ready);
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> park(WidgetTester tester, ProviderContainer c) async {
    c.read(vehicleProvider.notifier).setVehicleState(VehicleState.parked);
    await tester.pump(const Duration(seconds: 2));
  }

  /// What the companion sends over adb, as Kotlin hands it to Dart.
  Future<Map<String, Object?>?> ask(String method) async {
    const codec = StandardMethodCodec();
    final reply = await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      'in.abhijithvijayan.opendash.companion_query',
      codec.encodeMethodCall(MethodCall(method)),
      null,
    );
    final answer = codec.decodeEnvelope(reply!);
    return answer == null ? null : (jsonDecode(answer as String) as Map).cast<String, Object?>();
  }

  testWidgets('parked: "arrived from your phone", with Install now and Not now', (tester) async {
    stage();
    final c = await start(tester);
    expect(c.read(otaProvider).status, OtaStatus.ready);
    expect(card, findsOneWidget);
    expect(find.text('OpenDash 0.3.0 arrived from your phone'), findsOneWidget);
    expect(k('phone-update-install'), findsOneWidget);
    expect(k('phone-update-later'), findsOneWidget);
    expect(tester.getSize(k('phone-update-later')).height, greaterThanOrEqualTo(64), reason: 'DashTouch.control: a labelled key');
  });

  testWidgets('not in READY or on the move: it waits for Park', (tester) async {
    stage();
    final c = await start(tester);
    await leavePark(tester, c);
    expect(card, findsNothing);
    c.read(vehicleProvider.notifier)
      ..setSideStand(false)
      ..setSpeed(20);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
    c.read(vehicleProvider.notifier).setSpeed(0);
    await tester.pump(const Duration(seconds: 3));
    await park(tester, c);
    expect(card, findsOneWidget);
  });

  testWidgets('Later: gone for this stop, back at the next Park, and the bell says it waits meanwhile', (tester) async {
    stage();
    final c = await start(tester);
    await tester.tap(k('phone-update-later'));
    await tester.pump();
    expect(card, findsNothing);
    expect(c.read(bellProvider), isTrue);
    expect(c.read(otaProvider).bell, isTrue, reason: 'Settings → Updates keeps its mark');
    await tester.pump(const Duration(minutes: 2));
    expect(card, findsNothing, reason: 'not again in the same stop');

    await leavePark(tester, c);
    await park(tester, c);
    expect(card, findsOneWidget);
    expect(AnalyticsLogger.instance.recent('selfupdate', 'phone_card').single['data'], {'build': 130, 'answer': 'later'});
  });

  testWidgets('Install now goes through the install\'s own gates, and the card is gone once it is installing', (tester) async {
    stage();
    final c = await start(tester);
    await tester.tap(k('phone-update-install'));
    await tester.pump();
    expect(c.read(passcodeGateProvider).open, isTrue);
    expect(platform.selfInstalls, isEmpty, reason: 'the passcode comes first');
    for (final d in [1, 2, 3, 4, 5, 6]) {
      c.read(passcodeGateProvider.notifier).enterDigit(d);
    }
    await tester.pump(const Duration(seconds: 2));
    expect(platform.selfInstalls.single, (MockPlatformService.incomingCopyPathFor(130), 130));
    expect(c.read(otaProvider).status, OtaStatus.installing);
    await leavePark(tester, c);
    await park(tester, c);
    expect(card, findsNothing);
  });

  testWidgets('one already installed (the phone installed it itself) is obsolete: no card', (tester) async {
    BuildInfo.number = 130;
    platform.installedBuild = 130;
    stage();
    final c = await start(tester);
    expect(c.read(otaProvider).status, OtaStatus.upToDate);
    expect(platform.incomingCleared, 1);
    expect(card, findsNothing);
  });

  testWidgets('one this dashboard downloaded itself gets no card', (tester) async {
    final c = await start(tester);
    unawaited(c.read(otaProvider.notifier).check());
    await tester.pump();
    unawaited(c.read(otaProvider.notifier).startDownload());
    await tester.pump(const Duration(seconds: 5));
    expect(c.read(otaProvider).status, OtaStatus.ready);
    expect(card, findsNothing);
  });

  testWidgets('the phone says a send has finished: looked at now, not at the next 30 s look', (tester) async {
    final c = await start(tester);
    stage();
    expect(c.read(otaProvider).status, OtaStatus.upToDate);
    expect(await ask('lookInbox'), {'v': 1, 'ok': true});
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.read(otaProvider).status, OtaStatus.ready);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsOneWidget);
  });

  group('the phone is about to install over OpenDash', () {
    final updating = k('companion-updating-cover');

    testWidgets('says so on the whole screen, and answers that it did', (tester) async {
      final c = await start(tester);
      expect(await ask('updating'), {'v': 1, 'shown': true});
      await tester.pump();
      expect(updating, findsOneWidget);
      expect(find.text('Updating OpenDash from your phone…'), findsOneWidget);
      await tester.pump(CompanionUpdating.hideAfter);
      expect(updating, findsNothing, reason: 'a stop that never came does not leave it up');
      expect(c.read(companionUpdatingProvider), isFalse);
    });

    testWidgets('not at the lock screen, and not on the move', (tester) async {
      final c = await start(tester);
      c.read(vehicleProvider.notifier).setLocked(true);
      await tester.pump(const Duration(seconds: 1));
      expect(await ask('updating'), {'v': 1, 'shown': false});
      await tester.pump();
      expect(updating, findsNothing);

      c.read(vehicleProvider.notifier)
        ..setLocked(false)
        ..setVehicleState(VehicleState.ready)
        ..setSideStand(false)
        ..setSpeed(20);
      await tester.pump(const Duration(seconds: 1));
      expect(await ask('updating'), {'v': 1, 'shown': false});
      await tester.pump();
      expect(updating, findsNothing);
    });
  });
}
