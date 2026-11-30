import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/state/control_panel.dart';
import 'package:opendash/state/riding_lockout.dart';
import 'package:opendash/state/screen_state.dart';

/// A pushed or creeping scooter reads 0, 1, 2 km/h in turn (2026-11-30:
/// seven ready/riding flips in 20 s, the quick controls closed 0.35 s
/// after opening). Above 1 km/h locks out at once, as stock's touch does;
/// 1 km/h only once it lasts; a stop releases only once it lasts.
class _Booted extends SessionNotifier {
  @override
  SessionState build() => const SessionState(booted: true, asleep: false);
}

void main() {
  late ProviderContainer c;

  setUp(() {
    RidingLockout.settle = RidingLockout.settleOnScooter;
    c = ProviderContainer(overrides: [sessionProvider.overrideWith(_Booted.new)]);
    c.read(vehicleProvider.notifier)
      ..setLocked(false)
      ..setVehicleState(VehicleState.ready)
      ..setSideStand(false);
    c.read(ridingLockoutProvider);
    c.read(controlPanelOpenProvider);
  });
  tearDown(() {
    c.dispose();
    RidingLockout.settle = Duration.zero;
  });

  bool lockout() => c.read(ridingLockoutProvider);
  void speed(int kmh) => c.read(vehicleProvider.notifier).setSpeed(kmh);

  testWidgets('above 1 km/h locks out at once', (tester) async {
    speed(2);
    expect(lockout(), isTrue);
    speed(0);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('1 km/h only after 1.5 s of it', (tester) async {
    speed(1);
    expect(lockout(), isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(lockout(), isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    expect(lockout(), isTrue);
    speed(0);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a stop releases after 1.5 s at zero, not at the first zero', (tester) async {
    speed(20);
    speed(0);
    expect(lockout(), isTrue);
    await tester.pump(const Duration(seconds: 1));
    speed(2);
    speed(0);
    await tester.pump(const Duration(seconds: 1));
    expect(lockout(), isTrue, reason: 'the blip restarted the wait');
    await tester.pump(const Duration(milliseconds: 600));
    expect(lockout(), isFalse);
  });

  testWidgets('a creep of 0 and 1 km/h never flips the screen or closes the quick controls', (tester) async {
    c.read(controlPanelOpenProvider.notifier).open();
    final screens = <ScreenState>[];
    c.listen(screenStateProvider, (_, s) => screens.add(s));
    for (var i = 0; i < 6; i++) {
      speed(1);
      await tester.pump(const Duration(milliseconds: 500));
      speed(0);
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(lockout(), isFalse);
    expect(screens.where((s) => s == ScreenState.riding), isEmpty);
    expect(c.read(controlPanelOpenProvider), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });
}
