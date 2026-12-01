import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme/typography.dart';

/// The island is drawn in Kotlin (`DashIsland.kt`), out of reach of
/// `test/conformance`, and read on the move over whatever app is open.
void main() {
  final src = File('android/app/src/main/kotlin/in/abhijithvijayan/opendash/DashIsland.kt').readAsStringSync();

  test('no island text is smaller than a riding label', () {
    final sizes = [for (final m in RegExp(r'textSize = (\d+(?:\.\d+)?)f').allMatches(src)) double.parse(m.group(1)!)];
    expect(sizes, isNotEmpty);
    expect(sizes.where((s) => s < DashType.ridingLabel), isEmpty);
  });

  test('the glass hides the app behind it', () {
    final glass = src.substring(src.indexOf('glass = if (light)'), src.indexOf('val (a0, a1, a2, a3)'));
    final alphas = [for (final m in RegExp(r'Color\.argb\((\d+),').allMatches(glass)) int.parse(m.group(1)!)];
    expect(alphas, hasLength(4));
    // Text from the app behind read through it at 84-90 % (2026-12-01).
    expect(alphas.every((a) => a >= 240), isTrue, reason: '$alphas');
  });

  // A paint's alpha scales its shader. The open panel's last chip left the
  // shared paint at 9 %, and the next frame drew the glass almost clear.
  test('the glass is drawn with an opaque paint, whatever was drawn before', () {
    final i = src.indexOf('fill.shader = glass');
    expect(i, greaterThan(0));
    final before = src.substring(src.lastIndexOf('\n', src.lastIndexOf('\n', i - 1) - 1), i);
    expect(before, contains('fill.color = Color.BLACK'));
  });
}
