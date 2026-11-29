import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';

void main() {
  // On Android 11 and later (Gen 3, Android 13) a package not named in the
  // manifest's <queries> reads as not installed. Weather, Brave and Send
  // Files were missing: found on the Android 13 emulator, where an installed
  // Weather showed "Install" and never reached the island's apps.
  test('every app Apps installs is declared in the manifest, so Android 11+ can see it', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final missing = [
      for (final app in appCatalog)
        if (app.downloadable && !manifest.contains('<package android:name="${app.package}" />')) app.id,
    ];
    expect(missing, isEmpty);
  });
}
