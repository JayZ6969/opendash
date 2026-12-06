import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Around the dashboard: what the Apps sheet over it is drawn on.
final dashBoundaryKey = GlobalKey(debugLabel: 'dash-boundary');

final dashSnapshotProvider = NotifierProvider<DashSnapshot, ui.Image?>(DashSnapshot.new);

/// One still of the dash, a quarter size and blurred once, behind the
/// Apps sheet: no live blur (the Adreno 506 cannot at frame rate). Dropped
/// when the sheet closes.
class DashSnapshot extends Notifier<ui.Image?> {
  static const scale = 0.25;
  static const sigma = 6.0;
  int _taken = 0;
  ui.Image? _image;

  @override
  ui.Image? build() {
    ref.onDispose(() => _image?.dispose());
    return null;
  }

  /// After the next frame, from [dashBoundaryKey] if it is on screen.
  void takeSoon() {
    final ticket = ++_taken;
    final WidgetsBinding binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      // No widgets at all (a provider test): nothing to take.
      return;
    }
    binding.addPostFrameCallback((_) {
      final box = dashBoundaryKey.currentContext?.findRenderObject();
      if (box is RenderRepaintBoundary && ticket == _taken) unawaited(take(box, ticket));
    });
  }

  Future<void> take(RenderRepaintBoundary boundary, [int? ticket]) async {
    final mine = ticket ?? ++_taken;
    try {
      final still = await boundary.toImage(pixelRatio: scale);
      final w = still.width, h = still.height;
      final recorder = ui.PictureRecorder();
      final paint = ui.Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: ui.TileMode.clamp);
      ui.Canvas(recorder).drawImage(still, ui.Offset.zero, paint);
      final blurred = await recorder.endRecording().toImage(w, h);
      still.dispose();
      if (!ref.mounted || mine != _taken) {
        blurred.dispose();
        return;
      }
      _image?.dispose();
      _image = blurred;
      state = blurred;
    } catch (_) {}
  }

  void drop() {
    _taken++;
    final image = _image;
    if (image == null) return;
    _image = null;
    state = null;
    image.dispose();
  }
}
