import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/dart.dart' show DartSha256;

import '../services/platform_provider.dart';
import '../services/prefs_service.dart';
import '../theme_pack/core_data.dart';

String sha256Hex(List<int> bytes) => [for (final b in const DartSha256().hashSync(bytes).bytes) b.toRadixString(16).padLeft(2, '0')].join();

/// One installed pack, as the index lists it.
class StoredPack {
  const StoredPack({
    required this.storedId,
    required this.sha256,
    required this.name,
    required this.version,
    required this.origin,
    required this.bytes,
    required this.checkedBuild,
    required this.pictures,
    this.setAside = false,
    this.gallery = false,
  });
  final String storedId, sha256, name, origin;
  final int version, bytes, checkedBuild;
  final bool setAside;

  /// Its SHA-256 was in a gallery index OpenDash verified itself when it
  /// was installed: only then is it the gallery's (its id in the usage
  /// ping, the Gallery label). Written by OpenDash alone, never from what
  /// a file says.
  final bool gallery;

  /// Each picture's name and the SHA-256 of the PNG OpenDash wrote for it.
  final Map<String, String> pictures;

  Map<String, Object?> toJson() => {
        'storedId': storedId,
        'sha256': sha256,
        'name': name,
        'version': version,
        'origin': origin,
        'bytes': bytes,
        'checkedBuild': checkedBuild,
        'pictures': pictures,
        if (setAside) 'setAside': true,
        if (gallery) 'gallery': true,
      };

  static StoredPack? fromJson(Object? j) {
    if (j is! Map) return null;
    final pictures = j['pictures'];
    if (j['storedId'] is! String || j['sha256'] is! String || j['name'] is! String || j['version'] is! int || j['origin'] is! String) return null;
    if (j['bytes'] is! int || j['checkedBuild'] is! int || pictures is! Map) return null;
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(j['sha256'] as String)) return null;
    return StoredPack(
      storedId: j['storedId'] as String,
      sha256: j['sha256'] as String,
      name: j['name'] as String,
      version: j['version'] as int,
      origin: j['origin'] as String,
      bytes: j['bytes'] as int,
      checkedBuild: j['checkedBuild'] as int,
      pictures: {
        for (final e in pictures.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
      },
      setAside: j['setAside'] == true,
      gallery: j['gallery'] == true,
    );
  }

  StoredPack withAside(bool on) => StoredPack(
      storedId: storedId, sha256: sha256, name: name, version: version, origin: origin, bytes: bytes, checkedBuild: checkedBuild, pictures: pictures, setAside: on, gallery: gallery);

  StoredPack withBuild(int build) => StoredPack(
      storedId: storedId, sha256: sha256, name: name, version: version, origin: origin, bytes: bytes, checkedBuild: build, pictures: pictures, setAside: setAside, gallery: gallery);
}

/// Installed packs: `<root>/packs/<sha256>/pack.odtheme`, `<picture>.png`
/// and `scrims.json`, written once through a temporary folder, and an index
/// in prefs, the same for every rider. A file that no longer matches the
/// SHA-256 the index holds is not read.
class PackStore {
  PackStore(this.root);
  final Directory root;

  static const indexKey = 'theme.packs';

  /// `<externalFilesDir>/themes`; null when Android gives no files folder.
  static PackStore? atBoot() {
    final dir = defaultPlatformService().externalFilesDir();
    return dir == null ? null : PackStore(Directory('$dir/themes'));
  }

  Directory get _packs => Directory('${root.path}/packs');
  Directory _dir(String sha) => Directory('${_packs.path}/$sha');

  List<StoredPack> index() {
    final raw = PrefsService.getString(indexKey, '');
    if (raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [for (final j in list) ?StoredPack.fromJson(j)];
    } on FormatException {
      return const [];
    }
  }

  void _save(List<StoredPack> packs) => unawaited(PrefsService.setString(indexKey, jsonEncode([for (final p in packs) p.toJson()])));

  /// Only a bundled pack goes by a plain id (`apex`): an installed one is
  /// always `pack:<space>/<id>`, so it never stands in for a built-in theme.
  static bool installedId(String storedId) => RegExp(r'^pack:([0-9a-f]{16}|local)/[a-z][a-z0-9-]{2,23}$').hasMatch(storedId);

  /// Null when written; otherwise why not, in the rider's words.
  String? write(String storedId, Uint8List packBytes, Map<String, Uint8List> pngs, Map<String, double> scrims,
      {required String name, required int version, required String origin, required int build, bool gallery = false}) {
    if (staged()?.storedId == storedId) discard();
    final entry = _files(storedId, packBytes, pngs, scrims, name: name, version: version, origin: origin, build: build, gallery: gallery);
    if (entry is String) return entry;
    final now = index();
    for (final old in now.where((p) => p.storedId == storedId)) {
      if (old.sha256 != (entry as StoredPack).sha256) _drop(old.sha256);
    }
    _save([...now.where((p) => p.storedId != storedId), entry as StoredPack]);
    return null;
  }

  /// The next version of an installed pack, written beside it and listed
  /// apart (`theme.packNext`), so the one in use stays whole until the rider
  /// keeps the new one ([promote]) or goes back ([discard]). One at a time.
  String? stage(String storedId, Uint8List packBytes, Map<String, Uint8List> pngs, Map<String, double> scrims,
      {required String name, required int version, required String origin, required int build, bool gallery = false}) {
    if (!index().any((p) => p.storedId == storedId)) return 'It is not installed.';
    discard();
    final entry = _files(storedId, packBytes, pngs, scrims, name: name, version: version, origin: origin, build: build, gallery: gallery, replacing: true);
    if (entry is String) return entry;
    unawaited(PrefsService.setString(nextKey, jsonEncode((entry as StoredPack).toJson())));
    return null;
  }

  static const nextKey = 'theme.packNext';

  /// The staged next version, if any.
  StoredPack? staged() {
    final raw = PrefsService.getString(nextKey, '');
    if (raw.isEmpty) return null;
    try {
      return StoredPack.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  /// The staged version takes the installed one's place; its old files go.
  StoredPack? promote() {
    final next = staged();
    if (next == null) return null;
    final now = index();
    for (final old in now.where((p) => p.storedId == next.storedId)) {
      if (old.sha256 != next.sha256) _drop(old.sha256);
    }
    _save([...now.where((p) => p.storedId != next.storedId), next]);
    unawaited(PrefsService.remove(nextKey));
    return next;
  }

  /// The staged version is dropped; the installed one is untouched.
  void discard() {
    final next = staged();
    if (next == null) return;
    if (!index().any((p) => p.sha256 == next.sha256)) _drop(next.sha256);
    unawaited(PrefsService.remove(nextKey));
  }

  void _drop(String sha) {
    if (_dir(sha).existsSync()) _dir(sha).deleteSync(recursive: true);
  }

  /// Writes the files of one pack; the entry for them, or why not.
  /// [replacing]: room is counted with the installed copy still there.
  Object _files(String storedId, Uint8List packBytes, Map<String, Uint8List> pngs, Map<String, double> scrims,
      {required String name, required int version, required String origin, required int build, required bool gallery, bool replacing = false}) {
    if (!installedId(storedId)) return 'This theme is not from a source OpenDash knows.';
    final now = index();
    final others = replacing ? now : now.where((p) => p.storedId != storedId).toList();
    final count = replacing ? others.length - 1 : others.length;
    if (count >= PackCore.maxPacks) return 'There is room for ${PackCore.maxPacks} themes; remove one first.';
    final bytes = packBytes.length + pngs.values.fold<int>(0, (a, b) => a + b.length);
    if (others.fold<int>(0, (a, p) => a + p.bytes) + bytes > PackCore.maxInstalledBytes) {
      return 'Installed themes may take 40 MB in all; remove one first.';
    }
    final sha = sha256Hex(packBytes);
    final tmp = Directory('${_packs.path}/.tmp-$sha');
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      tmp.createSync(recursive: true);
      File('${tmp.path}/pack.odtheme').writeAsBytesSync(packBytes);
      for (final MapEntry(:key, :value) in pngs.entries) {
        File('${tmp.path}/$key.png').writeAsBytesSync(value);
      }
      File('${tmp.path}/scrims.json').writeAsStringSync(jsonEncode(scrims));
      final dest = _dir(sha);
      if (dest.existsSync()) dest.deleteSync(recursive: true);
      tmp.renameSync(dest.path);
    } on FileSystemException {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      return 'The theme could not be written.';
    }
    return StoredPack(
      storedId: storedId,
      sha256: sha,
      name: name,
      version: version,
      origin: origin,
      bytes: bytes,
      checkedBuild: build,
      pictures: {for (final MapEntry(:key, :value) in pngs.entries) key: sha256Hex(value)},
      gallery: gallery,
    );
  }

  ({Uint8List pack, Map<String, String> pngPaths, Map<String, double> scrims})? read(StoredPack p) {
    try {
      final dir = _dir(p.sha256);
      final pack = File('${dir.path}/pack.odtheme').readAsBytesSync();
      if (sha256Hex(pack) != p.sha256) return null;
      final paths = <String, String>{};
      for (final MapEntry(:key, :value) in p.pictures.entries) {
        final f = File('${dir.path}/$key.png');
        if (sha256Hex(f.readAsBytesSync()) != value) return null;
        paths[key] = f.path;
      }
      final raw = jsonDecode(File('${dir.path}/scrims.json').readAsStringSync());
      if (raw is! Map) return null;
      return (
        pack: pack,
        pngPaths: paths,
        scrims: {
          for (final e in raw.entries)
            if (e.key is String && e.value is num) e.key as String: (e.value as num).toDouble(),
        },
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  void remove(String storedId) {
    if (staged()?.storedId == storedId) discard();
    final now = index();
    for (final p in now.where((p) => p.storedId == storedId)) {
      if (_dir(p.sha256).existsSync()) _dir(p.sha256).deleteSync(recursive: true);
    }
    _save([for (final p in now) if (p.storedId != storedId) p]);
  }

  void setAside(String storedId, bool on) => _save([for (final p in index()) p.storedId == storedId ? p.withAside(on) : p]);

  void checked(String storedId, int build) => _save([for (final p in index()) p.storedId == storedId ? p.withBuild(build) : p]);

  /// Clears what a crash left half written, and folders the index no longer lists.
  void tidy() {
    if (!_packs.existsSync()) return;
    final kept = {for (final p in index()) p.sha256, ?staged()?.sha256};
    for (final d in _packs.listSync().whereType<Directory>()) {
      final name = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (!kept.contains(name)) d.deleteSync(recursive: true);
    }
  }
}
