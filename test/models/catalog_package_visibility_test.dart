import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // On Android 11 and later (Gen 3, Android 13) a package the manifest's
  // <queries> does not make visible reads as not installed. Weather, Brave
  // and Send Files were missing: found on the Android 13 emulator, where an
  // installed Weather showed "Install" and never reached the island's apps.
  // Naming each package needed a release for every app added to the list
  // Apps fetches; asking for every launchable app does not.
  test('every launchable app is visible on Android 11+, so an app added to the list needs no release', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final queries = RegExp(r'<queries>([\s\S]*?)</queries>').firstMatch(manifest)?.group(1) ?? '';
    final intents = RegExp(r'<intent>([\s\S]*?)</intent>').allMatches(queries).map((m) => m.group(1)!);
    expect(
      intents.any((i) =>
          i.contains('<action android:name="android.intent.action.MAIN" />') &&
          i.contains('<category android:name="android.intent.category.LAUNCHER" />') &&
          !i.contains('<data')),
      isTrue,
    );
  });
}
