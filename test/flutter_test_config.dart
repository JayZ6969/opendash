import 'dart:async';
import 'dart:io';

import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/state/access_state.dart';
import 'package:opendash/state/auto_brightness.dart';
import 'package:opendash/state/bundled_packs.dart';
import 'package:opendash/state/riding_lockout.dart';
import 'package:opendash/state/riding_settings.dart';
import 'package:opendash/state/theme_state.dart';

/// Time-based theme switching and auto brightness are on by default, so
/// every test would otherwise look different after dark. Noon unless a
/// test pins its own.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AutoThemeScheduler.clock = () => DateTime(2026, 1, 1, 12);
  AutoBrightness.clock = () => DateTime(2026, 1, 1, 12);
  RidingFeature.debugDefaults = const {RidingFeature.autoBrightness: false};
  AccessNotifier.debugAskAfterUnlock = false;
  RidingLockout.settle = Duration.zero;
  // A frozen copy of catalog/catalog.json, so changing the app list (which
  // needs no release) never turns a test red. test/catalog/ checks the
  // real file.
  // The themes shipped as packs, read from the tree as the app reads its assets.
  BundledPacks.debugLoadFromDisk();
  CatalogStore.debugUseBundled(File('test/fixtures/catalog/bundled.json').readAsStringSync());
  await testMain();
}
