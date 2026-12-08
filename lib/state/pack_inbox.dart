import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/build_info.dart';
import '../services/picture_codec.dart';
import '../services/platform_provider.dart';
import '../theme/pack_colors.dart';
import '../theme_pack/core_data.dart';
import '../theme_pack/ground_check.dart';
import '../theme_pack/pack_check.dart';
import '../theme_pack/pack_format.dart';
import '../theme_pack/picture_check.dart';
import '../themes/pack/pack_theme.dart';
import '../themes/registry.dart';
import 'ground.dart';
import 'pack_registry.dart';
import 'pack_store.dart';
import 'riding_lockout.dart';
import 'theme_choice.dart';
import 'theme_states.dart';
import 'active_theme.dart';
import 'theme_trial.dart';
import 'toast_state.dart';
import '../models/catalog_format.dart' show withdrawnMatch;
import '../theme_pack/gallery_index.dart' show galleryIndexMaxBytes, gallerySigMaxBytes;
import 'catalog_state.dart' show catalogWithdrawnPacksProvider;
import 'gallery_state.dart';

/// `<externalFilesDir>/companion`, where the companion leaves what it sends.
final packInboxDirProvider = Provider<Directory?>((ref) {
  final dir = ref.read(platformServiceProvider).externalFilesDir();
  return dir == null ? null : Directory('$dir/companion');
});

final packStoreProvider = Provider<PackStore?>((ref) {
  final dir = ref.read(platformServiceProvider).externalFilesDir();
  return dir == null ? null : PackStore(Directory('$dir/themes'));
});

final _sha = RegExp(r'^[0-9a-f]{64}$');
final _space = RegExp(r'^(local|[0-9a-f]{16})$');
final _unsafe = RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u2028\u2029\u202A-\u202E\u2060-\u2069\uFEFF]', unicode: true);

const _pendingMax = 16 * 1024;
const _pictureMax = 8 * 1024 * 1024;

/// `theme-pack-pending.json`: `{"v":1,"packs":[{"sha256","space","sourceName"}],"try":sha|null}`; null when not that.
({List<({String sha256, String space, String sourceName})> packs, String? tryIt})? readPackPending(String raw) {
  try {
    final j = jsonDecode(raw);
    if (j is! Map || j['v'] != 1 || j['packs'] is! List) return null;
    final list = j['packs'] as List;
    if (list.isEmpty || list.length > PackCore.maxPacks) return null;
    final packs = <({String sha256, String space, String sourceName})>[];
    for (final p in list) {
      if (p is! Map) return null;
      final sha = p['sha256'], space = p['space'], name = p['sourceName'];
      if (sha is! String || !_sha.hasMatch(sha) || space is! String || !_space.hasMatch(space)) return null;
      if (name is! String || name.runes.length > 24 || _unsafe.hasMatch(name)) return null;
      packs.add((sha256: sha, space: space, sourceName: name));
    }
    final t = j['try'];
    if (t != null && (t is! String || !packs.any((p) => p.sha256 == t))) return null;
    return (packs: packs, tryIt: t as String?);
  } on FormatException {
    return null;
  }
}

/// `own-picture-pending.json`: `{"v":1,"theme":id,"dash":sha|null,"lock":sha|null,"extra":0..0.4,"side":"dark"|"light"|"both"}`;
/// null when not that. The picture shows, and is checked, under that side's palettes.
({String theme, String? dash, String? lock, double extra, String side})? readOwnPicturePending(String raw) {
  try {
    final j = jsonDecode(raw);
    if (j is! Map || j['v'] != 1) return null;
    final theme = j['theme'], dash = j['dash'], lock = j['lock'], extra = j['extra'] ?? 0, side = j['side'] ?? 'both';
    if (side is! String || !const {'dark', 'light', 'both'}.contains(side)) return null;
    if (theme is! String || theme.length > 48 || !RegExp(r'^[a-z][a-z0-9:/-]*$').hasMatch(theme)) return null;
    if (dash != null && (dash is! String || !_sha.hasMatch(dash))) return null;
    if (lock != null && (lock is! String || !_sha.hasMatch(lock))) return null;
    if (dash == null && lock == null) return null;
    if (extra is! num || !extra.isFinite || extra < 0 || extra > 0.4) return null;
    return (theme: theme, dash: dash as String?, lock: lock as String?, extra: extra.toDouble(), side: side);
  } on FormatException {
    return null;
  }
}

final packInboxProvider = NotifierProvider<PackInbox, void>(PackInbox.new);

/// Installs the packs and pictures the companion sent, only while not
/// riding and unlocked; otherwise at the next such moment. Each is checked
/// here, whatever checked it before.
class PackInbox extends Notifier<void> {
  bool _waiting = false;
  Future<void>? _running;

  /// The look in progress, for tests.
  Future<void> get settled => _running ?? Future.value();

  @override
  void build() {
    void retry() {
      if (_waiting && !_held) scheduleMicrotask(() => ref.mounted ? look() : null);
      if (_recheckWaiting && !_held) scheduleMicrotask(() => ref.mounted ? recheck() : null);
    }

    ref.listen(ridingLockoutProvider, (_, _) => retry());
    ref.listen(vehicleProvider.select((v) => v.locked), (_, _) => retry());
  }

  bool get _held => ref.read(ridingLockoutProvider) || ref.read(vehicleProvider).locked;

  Future<void> look() => _running ??= _look().whenComplete(() => _running = null);

  /// Takes [id] off the scooter. The kept theme goes to Classic first.
  void remove(String id) {
    if (ref.read(themeTrialProvider)?.to == id) ref.read(themeTrialProvider.notifier).revert('removed');
    if (ref.read(storedThemeIdProvider) == id) keepTheme(ref, classicTheme.id);
    ref.read(packStoreProvider)?.remove(id);
    PackRegistry.drop(id);
    ref.read(installedThemesProvider.notifier).changed();
    logEvent('theme', 'pack_removed', {'id': id});
  }

  /// Takes the rider's own picture off [themeId]'s dash or lock ([part]).
  void removeOwnPicture(String themeId, String part) {
    final grounds = {...ThemeChoice.groundsFor(themeId)};
    final own = grounds.remove(part);
    if (own is Map && own['file'] is String) {
      final f = File(own['file'] as String);
      if (f.existsSync()) f.deleteSync();
    }
    ThemeChoice.setGroundsFor(themeId, grounds);
    ref.read(groundsRevisionProvider.notifier).bump();
    logEvent('theme', 'own_picture_removed', {'part': part});
  }

  /// The background of [themeId] the rider picked.
  void chooseBackground(String themeId, String background) {
    ThemeChoice.setGroundsFor(themeId, {...ThemeChoice.groundsFor(themeId), 'choice': background});
    ref.read(groundsRevisionProvider.notifier).bump();
  }

  Future<void> _look() async {
    final dir = ref.read(packInboxDirProvider);
    if (dir == null) return;
    final packs = File('${dir.path}/theme-pack-pending.json'), own = File('${dir.path}/own-picture-pending.json');
    if (!packs.existsSync() && !own.existsSync()) return;
    if (_held) {
      _waiting = true;
      return;
    }
    _waiting = false;
    if (packs.existsSync()) await _packs(dir, packs);
    if (!ref.mounted) return;
    if (own.existsSync()) await _own(dir, own);
  }

  String? _take(File f, int max) {
    try {
      final text = f.lengthSync() <= max ? f.readAsStringSync() : null;
      f.deleteSync();
      return text;
    } on FileSystemException {
      return null;
    }
  }

  Uint8List? _takeBytes(File f, int max) {
    try {
      if (!f.existsSync()) return null;
      final bytes = f.lengthSync() <= max ? f.readAsBytesSync() : null;
      f.deleteSync();
      return bytes;
    } on FileSystemException {
      return null;
    }
  }

  void _clear(Directory d) {
    try {
      if (d.existsSync()) d.deleteSync(recursive: true);
    } on FileSystemException {
      // Read again next time, and refused again.
    }
  }

  Null _refuse(String what, String why, {String? id, PackRule? rule}) {
    logEvent('theme', 'pack_refused', {'id': ?id, 'rule': rule?.name ?? why});
    ref.read(toastProvider.notifier).show('$what was not installed: $why');
  }

  Future<void> _packs(Directory dir, File pendingFile) async {
    final raw = _take(pendingFile, _pendingMax);
    final pending = raw == null ? null : readPackPending(raw);
    if (pending == null) {
      _clear(Directory('${dir.path}/theme-packs'));
      return _refuse('A theme', 'what the phone sent could not be read.');
    }
    // A gallery index the companion handed over with its packs: proof, for
    // this read, that a pack is the gallery's (spec §3, §6).
    final handed = await ref.read(galleryProvider.notifier).handOver(
          _takeBytes(File('${dir.path}/theme-packs/index.json'), galleryIndexMaxBytes),
          _takeBytes(File('${dir.path}/theme-packs/index.json.sig'), gallerySigMaxBytes),
        );
    if (!ref.mounted) return;
    String? tryId;
    for (final p in pending.packs) {
      final id = await _install(dir, p.sha256, p.space, p.sourceName, handed);
      if (id != null && p.sha256 == pending.tryIt) tryId = id;
      if (!ref.mounted) return;
    }
    _clear(Directory('${dir.path}/theme-packs'));
    ref.read(installedThemesProvider.notifier).changed();
    ref.read(groundsRevisionProvider.notifier).bump();
    if (tryId != null) ref.read(themeTrialProvider.notifier).start(tryId, source: 'companion');
  }

  /// The stored id when installed. [handed]: the hashes of a gallery index
  /// that came with the packs and verified.
  Future<String?> _install(Directory dir, String sha, String space, String sourceName, Set<String> handed) async {
    final bytes = _takeBytes(File('${dir.path}/theme-packs/$sha.odtheme'), PackCore.maxBytes);
    if (bytes == null || sha256Hex(bytes) != sha) return _refuse('A theme', 'the file did not arrive whole.');
    final gallery = handed.contains(sha) || ref.read(galleryProvider.notifier).proven(sha);
    // Only a verified index makes a pack the gallery's; one that says so
    // and is in none is refused. One that is listed is the gallery's
    // whatever space the phone said.
    if (space == galleryPackSpace && !gallery) {
      return _refuse('A theme', 'it says it is from the gallery, and the gallery does not list it.', rule: PackRule.format);
    }
    return installBytes(bytes, space: gallery ? galleryPackSpace : space, sourceName: gallery ? 'Gallery' : sourceName, gallery: gallery);
  }

  /// Checks [bytes] as the scooter checks every pack, re-encodes its
  /// pictures and stores it: the inbox's path and the gallery's. The stored
  /// id when installed; null, with the rider told why, when not.
  /// [gallery]: its hash is in a gallery index OpenDash verified.
  /// [stage]: the next version of an installed pack, written beside it for a
  /// trial (`PackStore.stage`); the installed one stays until Keep.
  Future<String?> installBytes(Uint8List bytes, {required String space, required String sourceName, bool gallery = false, bool stage = false}) async {
    final store = ref.read(packStoreProvider);
    if (store == null) return null;
    final sha = sha256Hex(bytes);
    final parsed = await Isolate.run(() => parsePack(bytes, fromGallery: gallery));
    final pack = parsed.pack;
    if (pack == null) return _refuse('A theme', parsed.refusals.first.message, rule: parsed.refusals.first.rule);
    final id = 'pack:$space/${pack.id}';
    if (withdrawnMatch(ref.read(catalogWithdrawnPacksProvider), sha256: sha, storedId: id, version: pack.version) != null) {
      return _refuse(pack.name, 'it was withdrawn.', id: id);
    }
    // A base that is another pack is not resolved yet.
    if (pack.dash case PackBase(id: final base) when base != 'classic') {
      return _refuse(pack.name, 'it needs a newer OpenDash.', id: id, rule: PackRule.format);
    }
    final old = store.index().where((p) => p.storedId == id).firstOrNull;
    if (old != null && old.version >= pack.version) {
      return _refuse(pack.name, 'version ${old.version} is already installed.', id: id);
    }
    if (stage && old == null) return _refuse(pack.name, 'it is not installed.', id: id);
    final codec = ref.read(pictureCodecProvider);
    final pictures = <String, PackPicture>{};
    final pngs = <String, Uint8List>{};
    for (final MapEntry(:key, :value) in pack.assets.entries) {
      final room = pictureRoom(pack, key);
      final coded = await codec.recode(value.data, size: room.size, fit: room.fit);
      if (coded == null) return _refuse(pack.name, 'the picture "$key" could not be read.', id: id, rule: PackRule.picture);
      pictures[key] = coded.rgba;
      pngs[key] = coded.png;
    }
    if (!ref.mounted) return null;
    final judged = judgePictures(pack, pictures);
    if (judged.refusal case final r?) return _refuse(pack.name, r.message, id: id, rule: r.rule);
    final scrims = judged.scrims;
    // "Gallery" is said only of a pack the gallery's index proved; a source
    // may not borrow the word.
    final origin = gallery
        ? 'Gallery'
        : space == 'local'
            ? 'Yours'
            : sourceName.toLowerCase().contains('gallery')
                ? 'Other source'
                : sourceName;
    final build = BuildInfo.number ?? 0;
    if (stage) {
      final failed = store.stage(id, bytes, pngs, scrims, name: pack.name, version: pack.version, origin: origin, build: build, gallery: gallery);
      if (failed != null) return _refuse(pack.name, failed, id: id);
      final theme = PackRegistry.loadStaged(store);
      if (theme == null) {
        store.discard();
        return _refuse(pack.name, 'it could not be read back.', id: id);
      }
      logEvent('theme', 'pack_staged', {'id': id, 'version': pack.version, 'from': old!.version});
      return theme.id;
    }
    final failed = store.write(id, bytes, pngs, scrims, name: pack.name, version: pack.version, origin: origin, build: build, gallery: gallery);
    if (failed != null) return _refuse(pack.name, failed, id: id);
    final entry = store.index().firstWhere((p) => p.storedId == id);
    final theme = PackRegistry.load(store, entry);
    if (theme == null) return _refuse(pack.name, 'it could not be read back.', id: id);
    PackRegistry.add(theme);
    logEvent('theme', 'pack_installed', {'id': id, 'version': pack.version, if (gallery) 'gallery': true});
    ref.read(toastProvider.notifier).show(old == null ? '${pack.name} is installed' : '${pack.name} is updated');
    return id;
  }

  bool _recheckWaiting = false;

  /// Installed packs checked on another build, checked again on this one:
  /// a pack that no longer passes is set aside (Classic for its rider,
  /// told once); one that passes is marked as checked here. At a stop.
  Future<void> recheck() async {
    final store = ref.read(packStoreProvider);
    if (store == null) return;
    if (_held) {
      _recheckWaiting = true;
      return;
    }
    _recheckWaiting = false;
    final build = BuildInfo.number ?? 0;
    for (final e in store.index()) {
      if (e.setAside || e.checkedBuild == build) continue;
      final why = await _stillPasses(store, e);
      if (!ref.mounted) return;
      if (why == null) {
        store.checked(e.storedId, build);
        continue;
      }
      ref.read(themeWithdrawalProvider.notifier).setAsideNow(e.storedId, e.name, why);
      store.setAside(e.storedId, true);
      PackRegistry.drop(e.storedId);
      ref.read(installedThemesProvider.notifier).changed();
      logEvent('theme', 'pack_set_aside', {'id': e.storedId});
    }
  }

  /// Null when [e] still passes; otherwise why not, in the rider's words.
  Future<String?> _stillPasses(PackStore store, StoredPack e) async {
    final files = store.read(e);
    if (files == null) return 'Its files changed on the scooter.';
    final pack = parsePack(files.pack, fromGallery: e.gallery).pack;
    if (pack == null) return 'This OpenDash cannot read it.';
    final pictures = await _storedPictures(pack, files.pngPaths);
    if (pictures == null) return 'Its picture could not be read.';
    return judgePictures(pack, pictures).refusal?.message;
  }

  /// [pack]'s pictures as stored, decoded again for the check; null when one
  /// cannot be read.
  Future<Map<String, PackPicture>?> _storedPictures(Pack pack, Map<String, String> pngPaths) async {
    final pictures = <String, PackPicture>{};
    for (final MapEntry(:key, :value) in pngPaths.entries) {
      final room = pictureRoom(pack, key);
      final coded = await ref.read(pictureCodecProvider).recode(File(value).readAsBytesSync(), size: room.size, fit: room.fit);
      if (coded == null) return null;
      pictures[key] = coded.rgba;
    }
    return pictures;
  }

  /// A rider's picture under a layout pack's dash, held to its elements as a
  /// picture the pack brought would be: the scrims by element path, with
  /// the rider's [extra]; or the first refusal.
  Future<({String? refusal, Map<String, double> scrims})> _ownUnderLayout(PackTheme theme, List<PackPalette> palettes, PackPicture picture, double extra) async {
    final pack = theme.layout!;
    final store = ref.read(packStoreProvider);
    final entry = store?.index().where((p) => p.storedId == theme.id).firstOrNull;
    final files = entry == null ? null : store!.read(entry);
    if (files == null) return (refusal: 'its theme\'s files changed on the scooter.', scrims: const <String, double>{});
    final pictures = await _storedPictures(pack, files.pngPaths);
    if (pictures == null) return (refusal: 'its theme\'s picture could not be read.', scrims: const <String, double>{});
    const own = '-own-';
    final under = Pack(
      format: pack.format,
      id: pack.id,
      version: pack.version,
      name: pack.name,
      blurb: pack.blurb,
      credits: pack.credits,
      minOpenDash: pack.minOpenDash,
      appearance: pack.appearance,
      family: pack.family,
      baseable: pack.baseable,
      ownPicture: pack.ownPicture,
      // The pack's own, with its colours of its own, on the picture's side.
      palettes: [for (final p in pack.palettes) if (palettes.any((x) => x.id == p.id)) p],
      assets: pack.assets,
      backgrounds: const [PackBackground(own, '', PackImage(own), PackImage(own))],
      host: pack.host,
      dash: pack.dash,
      charging: null,
      lock: null,
      preview: pack.preview,
    );
    final checked = checkPackFully(under, pictures: {...pictures, own: picture});
    if (checked.refusals.isNotEmpty) return (refusal: checked.refusals.first.message, scrims: const <String, double>{});
    return (refusal: null, scrims: {for (final MapEntry(:key, :value) in checked.scrims.entries) key: (value + extra).clamp(0.0, 1.0)});
  }

  Future<void> _own(Directory dir, File pendingFile) async {
    final raw = _take(pendingFile, _pendingMax);
    final pending = raw == null ? null : readOwnPicturePending(raw);
    final folder = Directory('${dir.path}/own-picture');
    if (pending == null) {
      _clear(folder);
      return _refuse('Your picture', 'what the phone sent could not be read.');
    }
    final theme = themeById(pending.theme);
    if (theme.id != pending.theme || !theme.ownPicture) {
      _clear(folder);
      return _refuse('Your picture', '${theme.id == pending.theme ? theme.name : 'that theme'} takes no picture of yours.');
    }
    final store = ref.read(packStoreProvider);
    if (store == null) return _clear(folder);
    final grounds = {...ThemeChoice.groundsFor(theme.id)};
    final palettes = [
      for (final p in theme.palettes)
        if (pending.side == 'both' || p.palette.isLight == (pending.side == 'light')) PackPalette(p.id, packColorsOf(p.palette)),
    ];
    if (palettes.isEmpty) {
      _clear(folder);
      return _refuse('Your picture', '${theme.name} has no ${pending.side} palette.');
    }
    for (final (part, sha) in [('dash', pending.dash), ('lock', pending.lock)]) {
      if (sha == null) continue;
      final bytes = _takeBytes(File('${folder.path}/$sha.img'), _pictureMax);
      if (bytes == null || sha256Hex(bytes) != sha) {
        _refuse('Your picture', 'the file did not arrive whole.');
        continue;
      }
      final coded = await ref.read(pictureCodecProvider).recode(bytes);
      if (!ref.mounted) return;
      if (coded == null) {
        _refuse('Your picture', 'it could not be read.');
        continue;
      }
      final Map<String, double> scrims;
      if (part == 'dash' && theme is PackTheme && theme.layout != null) {
        final r = await _ownUnderLayout(theme, palettes, coded.rgba, pending.extra);
        if (!ref.mounted) return;
        if (r.refusal != null) {
          _refuse('Your picture', r.refusal!, rule: PackRule.picture);
          continue;
        }
        scrims = r.scrims;
      } else {
        final regions = part == 'dash'
            ? [for (final r in theme.groundRegions) CoreRegion(r.id, r.rect, r.kind.name)]
            : PackCore.lockRegionsFor(theme.host.lock.layout.name);
        final r = checkGroundUnder(regions, palettes, coded.rgba, where: 'picture', extra: pending.extra, riding: part == 'dash');
        if (r.refusals.isNotEmpty) {
          _refuse('Your picture', r.refusals.first.message, rule: PackRule.picture);
          continue;
        }
        scrims = r.scrims;
      }
      final safe = theme.id.replaceAll(RegExp(r'[^a-z0-9-]'), '_');
      final file = File('${store.root.path}/own/$safe-$part-${sha256Hex(coded.png).substring(0, 12)}.png');
      try {
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(coded.png);
      } on FileSystemException {
        _refuse('Your picture', 'it could not be written.');
        continue;
      }
      final before = grounds[part];
      if (before is Map && before['file'] is String && before['file'] != file.path) {
        final old = File(before['file'] as String);
        if (old.existsSync()) old.deleteSync();
      }
      grounds[part] = {'file': file.path, 'scrims': scrims, 'side': pending.side};
      logEvent('theme', 'own_picture', {'theme': theme.id.startsWith('pack:') ? 'pack' : theme.id, 'part': part});
    }
    _clear(folder);
    ThemeChoice.setGroundsFor(theme.id, grounds);
    ref.read(groundsRevisionProvider.notifier).bump();
  }
}

/// [pack] judged with its pictures as OpenDash decoded them: the first
/// refusal, or the scrims to store (`classic.<region>`, `lock.<region>`).
({PackRefusal? refusal, Map<String, double> scrims}) judgePictures(Pack pack, Map<String, PackPicture> pictures) {
  final checked = checkPackFully(pack, pictures: pictures);
  if (checked.refusals.isNotEmpty) return (refusal: checked.refusals.first, scrims: const {});
  final scrims = {...checked.scrims};
  if (pack.lock?.background case final lockBg?) {
    for (final p in pack.palettes) {
      if ((p.light ? lockBg.light : lockBg.dark) case PackImage(:final asset)) {
        final picture = pictures[asset];
        if (picture == null) return (refusal: PackRefusal(PackRule.picture, 'assets.$asset', 'The picture was not decoded.'), scrims: const {});
        final r = checkGroundUnder(PackCore.lockRegionsFor(pack.host.lockLayout), [p], picture, where: 'lock', riding: false);
        if (r.refusals.isNotEmpty) return (refusal: r.refusals.first, scrims: const {});
        for (final MapEntry(:key, :value) in r.scrims.entries) {
          scrims['lock.$key'] = (scrims['lock.$key'] ?? 0) > value ? scrims['lock.$key']! : value;
        }
      }
    }
  }
  return (refusal: null, scrims: scrims);
}
