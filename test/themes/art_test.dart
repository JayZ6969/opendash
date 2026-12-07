import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/theme_pack/pack_format.dart';
import 'package:opendash/themes/engine/art/motion_art.dart';
import 'package:opendash/themes/motion/motion_theme.dart';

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
