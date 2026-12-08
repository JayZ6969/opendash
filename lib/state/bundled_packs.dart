import 'dart:io' show File;

import 'package:flutter/services.dart' show AssetBundle;
import 'package:flutter/widgets.dart' show CustomPainter;

import '../themes/pack/previews/apex_preview.dart';
import '../themes/pack/previews/cockpit_preview.dart';
import '../themes/pack/previews/motion_preview.dart';
import '../themes/engine/theme_api.dart';
import '../themes/pack/pack_theme.dart';
import 'pack_registry.dart';

/// The themes OpenDash ships as packs (`assets/packs/<id>.odtheme`), under
/// their plain ids: what a rider chose as Apex or Pulse before is the pack
/// of that id now. Each is checked when OpenDash is built
/// (`test/theme_pack/bundled_packs_test.dart`), not again on the scooter.
///
/// The files are read once, before anything asks for a theme. One that does
/// not read or build has no code behind it: it is left out, the theme of
/// that id shows as Classic for the run, and [failed] names it for the log.
abstract final class BundledPacks {
  /// In the registry's order, after Classic.
  static const ids = ['apex', 'pulse', 'ember', 'blades', 'ribbon', 'terrain', 'cockpit'];

  static final _bytes = <String, List<int>>{};
  static List<PackTheme>? _themes;

  /// The ids whose pack did not read or build this run.
  static final failed = <String>[];

  /// How long reading and building the packs took at this start.
  static Duration took = Duration.zero;

  /// Each bundled theme's own card picture, as before it was a pack.
  static CustomPainter? Function(DashPalette)? previewOf(String id) => switch (id) {
        'apex' => ApexPreview.new,
        'pulse' => (p) => MotionPreview(p, MotionArtPreview.pulse),
        'ember' => (p) => MotionPreview(p, MotionArtPreview.ember),
        'blades' => (p) => MotionPreview(p, MotionArtPreview.blades),
        'ribbon' => (p) => MotionPreview(p, MotionArtPreview.ribbon),
        'terrain' => (p) => MotionPreview(p, MotionArtPreview.terrain),
        'cockpit' => CockpitPreview.new,
        _ => null,
      };

  /// Reads the files from the app's assets. Before the first theme is asked for.
  static Future<void> load(AssetBundle bundle) async {
    final clock = Stopwatch()..start();
    for (final id in ids) {
      try {
        _bytes[id] = (await bundle.load('assets/packs/$id.odtheme')).buffer.asUint8List();
      } catch (_) {
        // Left out: [themes] says so.
      }
    }
    _themes = null;
    themes();
    took = clock.elapsed;
  }

  /// For tests, which have no asset bundle: the files as they lie in the tree.
  static void debugLoadFromDisk({String folder = 'assets/packs'}) {
    _bytes.clear();
    for (final id in ids) {
      final f = File('$folder/$id.odtheme');
      if (f.existsSync()) _bytes[id] = f.readAsBytesSync();
    }
    _themes = null;
  }

  /// For a test of a pack that fails: [bytes] stand in for [id]'s file.
  static void debugSet(String id, List<int>? bytes) {
    bytes == null ? _bytes.remove(id) : _bytes[id] = bytes;
    _themes = null;
  }

  /// The bundled pack's version of [id]; 0 when it did not read or build.
  static int versionOf(String id) => themes().where((t) => t.id == id).firstOrNull?.layout?.version ?? 0;

  /// The packs that read and build, in order.
  static List<PackTheme> themes() {
    if (_themes case final t?) return t;
    failed.clear();
    final out = <PackTheme>[];
    for (final id in ids) {
      PackTheme? t;
      try {
        final bytes = _bytes[id];
        t = bytes == null ? null : PackRegistry.bundled(bytes, preview: previewOf(id));
      } catch (_) {
        t = null;
      }
      if (t == null || t.id != id || t.host.validate().isNotEmpty || t.palettes.isEmpty) {
        failed.add(id);
      } else {
        out.add(t);
      }
    }
    return _themes = out;
  }
}
