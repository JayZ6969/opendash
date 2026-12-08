import 'dart:convert';
import 'dart:typed_data';

import '../services/build_info.dart';
import '../services/prefs_service.dart';
import '../theme_pack/pack_format.dart';
import 'pack_store.dart';

/// Off until Cockpit's code leaves the app (the owner's gate in the theme
/// store spec, §9): only then does a rider who kept Cockpit need the pack.
const carryCockpit = false;

/// The gallery's space, the first 16 hex of the SHA-256 of its key, which
/// phase 6 makes. Until then a placeholder of the right form.
const galleryPackSpace = String.fromEnvironment('GALLERY_SPACE', defaultValue: '0000000000000000');

/// Riders who kept Cockpit keep it: on the first start after the update the
/// Cockpit pack carried in the APK is installed as the gallery's Cockpit
/// pack and their choice moves to it, palettes and accents with it. Nobody
/// else is given it. Runs once.
abstract final class CockpitCarry {
  static const storedId = 'pack:$galleryPackSpace/cockpit';
  static const _done = PrefsKeys.cockpitCarried;
  static const _sha = PrefsKeys.cockpitCarriedSha;

  /// [bytes]: the pack to install; it is installed only when they are
  /// [carriedBytes] (the APK's own copy, which they default to) exactly.
  static void atBoot({required PackStore? store, required List<int> bytes, List<int>? carriedBytes, bool enabled = carryCockpit}) {
    if (!enabled || store == null || PrefsService.getBool(_done, false)) return;
    final raw = PrefsService.getString(PrefsKeys.themeChoice, '');
    Map<String, dynamic>? choice;
    try {
      final j = raw.isEmpty ? null : jsonDecode(raw);
      if (j is Map<String, dynamic>) choice = j;
    } on FormatException {
      choice = null;
    }
    if (choice == null || choice['theme'] != 'cockpit') return _finish();
    final carried = carriedBytes ?? bytes;
    final sha = sha256Hex(bytes);
    if (sha != sha256Hex(carried)) return _finish();
    final pack = parsePack(bytes, bundled: true).pack;
    if (pack == null || pack.id != 'cockpit') return _finish();
    final failed = store.write(storedId, Uint8List.fromList(bytes), const {}, const {},
        name: pack.name, version: pack.version, origin: 'Gallery', build: BuildInfo.number ?? 0);
    if (failed != null) return _finish();
    PrefsService.setString(_sha, sha);
    // The palette ids are the same in the pack: only the theme's id moves.
    PrefsService.setString(PrefsKeys.themeChoice, jsonEncode({...choice, 'theme': storedId}));
    _finish();
  }

  static void _finish() => PrefsService.setBool(_done, true);

  /// Whether [e] is the carried Cockpit pack, byte for byte: the one stored
  /// pack read as a bundled one, under its plain id.
  static bool isCarried(StoredPack e) => e.storedId == storedId && e.sha256 == PrefsService.getString(_sha, '');
}
