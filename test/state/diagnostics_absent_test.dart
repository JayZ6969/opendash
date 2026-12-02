import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/diagnostics_methods.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/services/recovery_service.dart';
import 'package:opendash/state/diagnostics_absent.dart';
import 'package:opendash/state/scooter_capabilities.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Scooter extends VehicleNotifier {
  @override
  VehicleData build() => super.build().copyWith(moveOsVersion: '');
  void moveOs(String v) => state = state.copyWith(moveOsVersion: v);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
    recoveryService.executeAbsent = false;
  });
  tearDown(() {
    PrefsService.resetForTest();
    recoveryService.executeAbsent = false;
  });

  ProviderContainer container() {
    final c = ProviderContainer(overrides: [vehicleProvider.overrideWith(_Scooter.new)]);
    c.listen(diagnosticsAbsentProvider, (_, _) {});
    return c;
  }

  test('learned before the version is known, stored once it is, and offered nowhere', () {
    final c = container();
    recoveryService.onAbsent!(DiagMethod.execute);
    expect(c.read(scooterCapabilitiesProvider).diagnostics(DiagMethod.execute), isFalse);
    expect(c.read(scooterCapabilitiesProvider).diagnostics(DiagMethod.init), isTrue);
    expect(PrefsService.keysStartingWith('diagAbsent:'), isEmpty);
    (c.read(vehicleProvider.notifier) as _Scooter).moveOs('4.0.5');
    expect(PrefsService.getString(DiagnosticsAbsent.keyFor('4.0.5'), ''), DiagMethod.execute);
    c.dispose();

    final next = container();
    expect(recoveryService.executeAbsent, isTrue, reason: 'unknown software uses the conservative remembered union');
    (next.read(vehicleProvider.notifier) as _Scooter).moveOs('4.0.5');
    expect(next.read(diagnosticsAbsentProvider), {DiagMethod.execute});
    expect(recoveryService.executeAbsent, isTrue, reason: 'nothing is sent on the next start');
    next.dispose();
  });

  test('a software update that adds the method brings the feature back', () {
    PrefsService.setString(DiagnosticsAbsent.keyFor('4.0.5'), DiagMethod.execute);
    final c = container();
    (c.read(vehicleProvider.notifier) as _Scooter).moveOs('4.0.5');
    expect(c.read(scooterCapabilitiesProvider).diagnostics(DiagMethod.execute), isFalse);
    (c.read(vehicleProvider.notifier) as _Scooter).moveOs('5.0.2');
    expect(c.read(scooterCapabilitiesProvider).diagnostics(DiagMethod.execute), isTrue);
    expect(recoveryService.executeAbsent, isFalse);
    c.dispose();
  });
}
