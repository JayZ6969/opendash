import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Compares two render sets pixel by pixel:
/// `flutter test tool/display_review/compare_test.dart --dart-define=A=build/a --dart-define=B=build/b`
/// Prints, per file, how many pixels differ and the bounding box of the
/// difference. Asserts nothing: a clock on screen differs between runs.
const a = String.fromEnvironment('A', defaultValue: 'build/review-before');
const b = String.fromEnvironment('B', defaultValue: 'build/review-after');

Future<(int, int, List<int>)> _rgba(File f) async {
  final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
  final img = (await codec.getNextFrame()).image;
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (img.width, img.height, data!.buffer.asUint8List().toList());
}

void main() {
  test('compare', () async {
    final files = Directory(a).listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList()
      ..sort((x, y) => x.path.compareTo(y.path));
    for (final fa in files) {
      final name = fa.uri.pathSegments.last;
      final fb = File('$b/$name');
      if (!fb.existsSync()) {
        // ignore: avoid_print
        print('MISSING $name');
        continue;
      }
      final (w, h, pa) = await _rgba(fa);
      final (w2, h2, pb) = await _rgba(fb);
      if (w != w2 || h != h2) {
        // ignore: avoid_print
        print('SIZE $name ${w}x$h vs ${w2}x$h2');
        continue;
      }
      var n = 0, x0 = w, y0 = h, x1 = -1, y1 = -1;
      for (var i = 0; i < w * h; i++) {
        final o = i * 4;
        if (pa[o] != pb[o] || pa[o + 1] != pb[o + 1] || pa[o + 2] != pb[o + 2] || pa[o + 3] != pb[o + 3]) {
          n++;
          final x = i % w, y = i ~/ w;
          if (x < x0) x0 = x;
          if (y < y0) y0 = y;
          if (x > x1) x1 = x;
          if (y > y1) y1 = y;
        }
      }
      // ignore: avoid_print
      print(n == 0 ? 'SAME $name' : 'DIFF $name $n px in ($x0,$y0)-($x1,$y1)');
    }
  });
}
