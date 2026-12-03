import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a changed bundled helper has a newer versionCode than the released helper', () {
    final check = Process.runSync('bash', ['scripts/check-helper-version.sh']);
    expect(check.exitCode, 0, reason: '${check.stdout}${check.stderr}');
  });
}
