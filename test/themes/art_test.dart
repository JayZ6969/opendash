import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme_pack/pack_format.dart';
import 'package:opendash/themes/engine/art/motion_art.dart';

/// Where the Motion layout (now the Motion packs, assets/packs/) puts its
/// figures, as its code had them.
abstract final class MotionLayout {
  static const center = Offset(640, 370);
  static const hero = Rect.fromLTWH(440, 284, 400, 168);
  static const unitTop = 452.0;
  static const figuresTop = 568.0;
}

void main() {
  test('the art keeps to the Motion layout it was drawn for', () {
    expect(ArtLayout.center, MotionLayout.center);
    expect(ArtLayout.hero, MotionLayout.hero);
    expect(ArtLayout.unitTop, MotionLayout.unitTop);
    expect(ArtLayout.figuresTop, MotionLayout.figuresTop);
    expect(artFloor, MotionLayout.figuresTop - 16);
  });

  test('every art a pack may name is core\'s', () {
    for (final name in PackArt.names) {
      expect(createArt(name), isA<MotionArt>(), reason: name);
    }
    expect(() => createArt('script'), throwsArgumentError);
  });
}
