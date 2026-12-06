import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/services/rider_prefs.dart';
import 'package:opendash/state/riding_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('every stored key is classified', () {
    test('each PrefsKeys value is per rider or device, never both', () {
      final source = File('lib/services/prefs_service.dart').readAsStringSync();
      final values = RegExp(r"static const \w+ = '([^']+)';").allMatches(source).map((m) => m[1]!).toList();
      expect(values, isNotEmpty);
      for (final v in values) {
        final rider = RiderPrefs.perRider.contains(v);
        final device = RiderPrefs.device.contains(v);
        expect(rider != device, isTrue, reason: '$v must be in exactly one of RiderPrefs.perRider and RiderPrefs.device');
      }
      for (final k in [...RiderPrefs.perRider, ...RiderPrefs.device]) {
        expect(values, contains(k), reason: '$k is classified but not a PrefsKeys value');
      }
    });

    test('riding features: the ones the scooter keeps for everyone stay device-wide', () {
      for (final f in RidingFeature.values) {
        final key = PrefsKeys.ridingFeature(f.name);
        final device = {
          RidingFeature.sideStandCutOff,
          RidingFeature.vacationMode,
          RidingFeature.fallDetection,
          RidingFeature.tamper,
        }.contains(f);
        expect(RiderPrefs.isPerRider(key), !device, reason: key);
      }
      expect(RiderPrefs.isPerRider(PrefsKeys.ridingFeature('apb')), isTrue);
    });

    test('the keys stored outside PrefsKeys and the rider bookkeeping are device-wide', () {
      for (final k in ['faultHistory', 'lastKnown', '${PrefsKeys.appEntry}.x', '${PrefsKeys.accessDeclined}.y']) {
        expect(RiderPrefs.isPerRider(k), isFalse, reason: k);
      }
      for (final k in [PrefsKeys.riderLast, PrefsKeys.riderOwner, PrefsKeys.ridersKnown]) {
        expect(RiderPrefs.device, contains(k));
      }
    });
  });

  group('which rider a profile is', () {
    test('the first owner seen keeps the plain keys', () {
      expect(RiderPrefs.resolve(key: 'aa', type: 'OWNER', owner: null), (namespace: '', owner: 'aa'));
      expect(RiderPrefs.resolve(key: 'aa', type: 'OWNER', owner: 'aa'), (namespace: '', owner: 'aa'));
      expect(RiderPrefs.resolve(key: 'aa', type: null, owner: 'aa'), (namespace: '', owner: 'aa'));
    });

    test('anyone else gets a namespace of their own, a new owner after a transfer too', () {
      expect(RiderPrefs.resolve(key: 'bb', type: 'SECONDARY', owner: 'aa'), (namespace: 'bb', owner: 'aa'));
      expect(RiderPrefs.resolve(key: 'bb', type: 'SECONDARY', owner: null), (namespace: 'bb', owner: null));
      expect(RiderPrefs.resolve(key: 'cc', type: 'OWNER', owner: 'aa'), (namespace: 'cc', owner: 'aa'));
      expect(RiderPrefs.resolve(key: 'bb', type: null, owner: 'aa'), (namespace: 'bb', owner: 'aa'));
    });

    test('nothing known decides nothing', () {
      expect(RiderPrefs.resolve(key: null, type: 'OWNER', owner: 'aa'), isNull);
      expect(RiderPrefs.resolve(key: '', type: 'OWNER', owner: 'aa'), isNull);
      expect(RiderPrefs.resolve(key: 'bb', type: null, owner: null), isNull);
    });

    test('a key that is not a plain hex digest is refused', () {
      expect(RiderPrefs.resolve(key: 'a.b', type: 'SECONDARY', owner: 'aa'), isNull);
      expect(RiderPrefs.resolve(key: 'x' * 65, type: 'SECONDARY', owner: 'aa'), isNull);
    });
  });

  group('the store per rider', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({
        PrefsKeys.themeChoice: '{"theme":"apex"}',
        PrefsKeys.use24h: true,
        PrefsKeys.brightness: 70,
        PrefsKeys.ridingFeature('smartDrl'): false,
        PrefsKeys.ridingFeature('sideStandCutOff'): true,
        PrefsKeys.analyticsEnabled: true,
        PrefsKeys.vin: 'V',
      });
      PrefsService.resetForTest();
      await PrefsService.init();
    });

    test('the owner\'s settings are where they always were: nothing to migrate', () {
      expect(PrefsService.rider, '');
      expect(PrefsService.getString(PrefsKeys.themeChoice, ''), '{"theme":"apex"}');
      expect(PrefsService.getBool(PrefsKeys.use24h, false), isTrue);
    });

    test('a rider seen for the first time starts from the owner\'s settings', () async {
      await PrefsService.useRider('bb');
      expect(PrefsService.rider, 'bb');
      expect(PrefsService.getString(PrefsKeys.themeChoice, ''), '{"theme":"apex"}');
      expect(PrefsService.getInt(PrefsKeys.brightness, 0), 70);
      expect(PrefsService.getBool(PrefsKeys.ridingFeature('smartDrl'), true), isFalse);
    });

    test('each rider\'s changes stay theirs; device keys are shared', () async {
      await PrefsService.useRider('bb');
      await PrefsService.setBool(PrefsKeys.use24h, false);
      await PrefsService.setString(PrefsKeys.themeChoice, '{"theme":"pulse"}');
      await PrefsService.setBool(PrefsKeys.analyticsEnabled, false);
      await PrefsService.setBool(PrefsKeys.ridingFeature('sideStandCutOff'), false);
      await PrefsService.useRider('');
      expect(PrefsService.getBool(PrefsKeys.use24h, false), isTrue);
      expect(PrefsService.getString(PrefsKeys.themeChoice, ''), '{"theme":"apex"}');
      expect(PrefsService.getBool(PrefsKeys.analyticsEnabled, true), isFalse);
      expect(PrefsService.getBool(PrefsKeys.ridingFeature('sideStandCutOff'), true), isFalse);
      await PrefsService.useRider('bb');
      expect(PrefsService.getBool(PrefsKeys.use24h, true), isFalse);
      expect(PrefsService.getString(PrefsKeys.themeChoice, ''), '{"theme":"pulse"}');
    });

    test('a rider seen before is not copied over again', () async {
      await PrefsService.useRider('bb');
      await PrefsService.remove(PrefsKeys.use24h);
      await PrefsService.useRider('');
      await PrefsService.setInt(PrefsKeys.brightness, 10);
      await PrefsService.useRider('bb');
      expect(PrefsService.has(PrefsKeys.use24h), isFalse);
      expect(PrefsService.getInt(PrefsKeys.brightness, 0), 70);
    });

    test('a start goes back to the last rider\'s settings', () async {
      await PrefsService.useRider('bb');
      await PrefsService.setBool(PrefsKeys.use24h, false);
      PrefsService.resetForTest();
      await PrefsService.init();
      expect(PrefsService.rider, 'bb');
      expect(PrefsService.getBool(PrefsKeys.use24h, true), isFalse);
    });

    test('per-rider keys found by prefix are the rider\'s own', () async {
      await PrefsService.useRider('bb');
      await PrefsService.setBool(PrefsKeys.ridingFeature('hillHold'), true);
      expect(PrefsService.keysStartingWith('riding_'), unorderedEquals(['riding_smartDrl', 'riding_hillHold', 'riding_sideStandCutOff']));
      await PrefsService.useRider('');
      expect(PrefsService.keysStartingWith('riding_'), unorderedEquals(['riding_smartDrl', 'riding_sideStandCutOff']));
    });
  });
}
