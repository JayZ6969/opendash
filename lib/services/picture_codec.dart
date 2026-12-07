import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme_pack/pack_format.dart';

/// A picture as OpenDash re-made it: its pixels for the check, and the PNG
/// that is stored and drawn. The author's bytes are never kept.
class CodedPicture {
  const CodedPicture(this.rgba, this.png);
  final PackPicture rgba;
  final Uint8List png;
}

abstract class PictureCodec {
  const PictureCodec();

  /// [bytes] decoded and drawn to cover [size], centred; null when refused.
  Future<CodedPicture?> recode(Uint8List bytes, {Size size = const Size(1280, 768)});
}

/// Swapped in tests that cannot run the engine's decoder.
final pictureCodecProvider = Provider<PictureCodec>((_) => const EnginePictureCodec());

class EnginePictureCodec extends PictureCodec {
  const EnginePictureCodec();

  static const maxSide = 8192;

  static bool _known(Uint8List b) =>
      (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) ||
      (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) ||
      (b.length > 12 && String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' && String.fromCharCodes(b.sublist(8, 12)) == 'WEBP');

  @override
  Future<CodedPicture?> recode(Uint8List bytes, {Size size = const Size(1280, 768)}) async {
    if (!_known(bytes)) return null;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? source, out;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width, h = descriptor.height;
      if (w < 1 || h < 1 || w > maxSide || h > maxSide) return null;
      final scale = math.max(size.width / w, size.height / h);
      final tw = math.max(1, (w * scale).ceil()), th = math.max(1, (h * scale).ceil());
      codec = await descriptor.instantiateCodec(targetWidth: tw, targetHeight: th);
      source = (await codec.getNextFrame()).image;
      final from = Rect.fromCenter(
          center: Offset(source.width / 2, source.height / 2), width: size.width, height: size.height);
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImageRect(source, from, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
      out = await rec.endRecording().toImage(size.width.round(), size.height.round());
      final rgba = await out.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      final png = await out.toByteData(format: ui.ImageByteFormat.png);
      if (rgba == null || png == null) return null;
      return CodedPicture(PackPicture(out.width, out.height, rgba.buffer.asUint8List()), png.buffer.asUint8List());
    } catch (_) {
      return null;
    } finally {
      source?.dispose();
      out?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
