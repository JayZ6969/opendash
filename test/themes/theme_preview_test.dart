import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/themes/registry.dart';

/// Every theme after Classic draws its own card in Settings → Display and
/// on the offer card: the generic dial says nothing about how it looks.
void main() {
  for (final theme in themeRegistry.skip(1)) {
    test('${theme.id} draws its own preview in every palette', () {
      for (final p in theme.palettes) {
        final painter = theme.preview(p.palette);
        expect(painter, isNotNull, reason: '${theme.id}/${p.id}');
        final recorder = PictureRecorder();
        painter!.paint(Canvas(recorder), const Size(190, 114));
        recorder.endRecording().dispose();
      }
    });
  }
}
