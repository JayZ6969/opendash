import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/dart.dart' show DartSha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_catalog.dart';
import '../models/catalog_format.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/platform_provider.dart';
import '../services/platform_service.dart';
import '../services/prefs_service.dart';

/// The key a fetched catalogue must be signed with. Empty in a build that
/// was given none, which then keeps to the copy it carries.
final catalogPublicKeyProvider = Provider<String>((_) => kCatalogPublicKey);

/// The catalogue the build carries: what is shown until a signed one is
/// kept, and the oldest one that may replace it. Tests override it.
final bundledCatalogProvider = Provider<String>((_) => CatalogStore.bundledJson);

/// The apps OpenDash offers, as [appCatalog] has them.
final catalogProvider = NotifierProvider<CatalogNotifier, List<CatalogApp>>(CatalogNotifier.new);

/// The theme entries of the catalogue in use, as written: the bundled
/// copy's until a fetched one is kept. Every accepted copy gives
/// [catalogProvider] a new list, so watching it is enough to follow them.
final catalogThemesProvider = Provider<List<Map<String, Object?>>>((ref) {
  ref.watch(catalogProvider);
  return ref.read(catalogProvider.notifier).themes;
});

/// The notices of the catalogue in use (`CatalogNotifier.notices`).
final catalogNoticesProvider = Provider<List<CatalogNotice>>((ref) {
  ref.watch(catalogProvider);
  return ref.read(catalogProvider.notifier).notices;
});

/// Where the project posts its news (`CatalogNotifier.links`).
final followLinksProvider = Provider<Map<String, String>>((ref) {
  ref.watch(catalogProvider);
  return ref.read(catalogProvider.notifier).links;
});

/// SHA-256 of [json]'s bytes, in hex: the mark of a copy that verified.
String catalogDigest(String json) =>
    [for (final b in const DartSha256().hashSync(utf8.encode(json)).bytes) b.toRadixString(16).padLeft(2, '0')].join();

/// The theme entries the boot path goes by, before anything can check a
/// signature: the kept copy if those exact bytes verified on an earlier run
/// and it is not older than [bundledJson], else the bundled copy's. Trusting
/// a copy a new key would refuse only ever moves a rider to Classic.
List<Map<String, Object?>> bootCatalogThemes({String? bundledJson}) {
  final bundled = parseCatalog(bundledJson ?? CatalogStore.bundledJson)!;
  final json = PrefsService.getString(PrefsKeys.catalogJson, '');
  final mark = PrefsService.getString(PrefsKeys.catalogVerified, '');
  if (json.isNotEmpty && mark.isNotEmpty && mark == catalogDigest(json)) {
    final doc = parseCatalog(json);
    if (doc != null && notOlder(doc, bundled.issued)) return doc.themes;
  }
  return bundled.themes;
}

/// [doc]'s entries, then every entry the code reads by id that [doc] left
/// out, taken from [bundled] and hidden: a catalogue can hide those, not
/// take them away. Then the [remembered] entries of apps riders have that
/// neither has, hidden too, so an app dropped from the catalogue stays on
/// Apps (and is still updated) for whoever installed it.
List<CatalogApp> mergeCatalog(CatalogDoc doc, CatalogDoc bundled, {List<CatalogApp> remembered = const []}) {
  final apps = _entries(doc);
  final have = {for (final a in apps) a.id};
  for (final e in bundled.apps) {
    if (kRequiredCatalogIds.contains(e['id']) && have.add(e['id']! as String)) {
      apps.add(CatalogApp.fromJson({...e, 'hidden': true}));
    }
  }
  for (final a in remembered) {
    if (have.add(a.id)) apps.add(CatalogApp.fromJson({...a.toJson(), 'hidden': true}));
  }
  return apps;
}

/// The entries kept under [PrefsKeys.appEntry] for apps found installed.
/// One that no longer reads, or that claims to be a system app, is left
/// out.
List<CatalogApp> rememberedApps() {
  final apps = <CatalogApp>[];
  final keys = PrefsService.keysStartingWith('${PrefsKeys.appEntry}.').toList()..sort();
  for (final key in keys) {
    try {
      final e = (jsonDecode(PrefsService.getString(key, '')) as Map).cast<String, Object?>();
      final app = CatalogApp.fromJson(e);
      if (app.downloadable && app.id != CatalogApp.androidSettingsId && app.id != CatalogApp.stockDashboardId) {
        apps.add(app);
      }
    } catch (_) {
      logEvent('catalog', 'dropped', {'id': key.substring(PrefsKeys.appEntry.length + 1), 'reason': 'remembered'});
    }
  }
  return apps;
}

/// The entries of [doc] this build can show. One it cannot read is dropped
/// on its own, not the file with it; so is anything claiming to be a system
/// app, which only the build itself may add.
List<CatalogApp> _entries(CatalogDoc doc) {
  final apps = <CatalogApp>[];
  for (final e in doc.apps) {
    final id = e['id'];
    if (id == CatalogApp.androidSettingsId || id == CatalogApp.stockDashboardId || e['systemApp'] == true) {
      logEvent('catalog', 'dropped', {'id': id, 'reason': 'system'});
      continue;
    }
    try {
      apps.add(CatalogApp.fromJson(e));
    } catch (_) {
      logEvent('catalog', 'dropped', {'id': id, 'reason': 'unreadable'});
    }
  }
  return apps;
}

/// Keeps [CatalogStore] on the newest signed catalogue: the copy kept from
/// the last fetch if it still verifies and is not older than the one the
/// build carries, then whatever GitHub Pages serves, checked again every
/// [refreshEvery], when Wi-Fi joins, and once more [retryAfter] a look that
/// got no usable answer.
class CatalogNotifier extends Notifier<List<CatalogApp>> {
  static const refreshEvery = Duration(hours: 6);

  /// A look that got nothing it could use (no answer, a Wi-Fi login page, a
  /// signature from another generation of the file) is tried once more
  /// this soon: a revocation should not wait six hours for the next.
  static const retryAfter = Duration(minutes: 15);

  /// After Wi-Fi joins, the next look comes this soon: on mobile data GitHub
  /// often never answers. Long enough for the link to settle (as for
  /// self-update).
  static const wifiSettle = Duration(seconds: 30);

  late CatalogDoc _bundled;

  Timer? _timer;
  Timer? _retry;
  Timer? _wifi;
  bool _busy = false;

  /// The catalogue in use when it is not the bundled one.
  CatalogDoc? _held;

  int get _issued => max(_held?.issued ?? 0, _bundled.issued);

  /// [bootCatalogThemes] until the kept copy is checked: what the boot
  /// path went by, so nothing reads the bundled copy's themes over a kept
  /// copy that verified before, and moves a rider off a theme it has back.
  List<Map<String, Object?>>? _bootThemes;

  /// The theme entries of the catalogue in use.
  List<Map<String, Object?>> get themes => _bootThemes ?? (_held ?? _bundled).themes;

  /// The apps riders are warned about, from the catalogue in use.
  List<Map<String, Object?>> get flagged => (_held ?? _bundled).flagged;

  /// The notices of the catalogue in use that read; each one that does not
  /// is logged once, by id and reason only.
  List<CatalogNotice> get notices {
    final doc = _held ?? _bundled;
    if (!identical(doc, _noticesOf)) {
      _noticesOf = doc;
      final read = readNotices(doc.notices);
      for (final (id, reason) in read.dropped) {
        logEvent('notices', 'dropped', {'id': id, 'reason': reason});
      }
      for (final (id, part) in read.ignored) {
        logEvent('notices', 'dropped', {'id': id, 'reason': part, 'kept': true});
      }
      _notices = read.notices;
    }
    return _notices;
  }

  CatalogDoc? _noticesOf;
  List<CatalogNotice> _notices = const [];

  /// The project's pages from the catalogue in use, or the build's own when
  /// it names none.
  Map<String, String> get links {
    final l = (_held ?? _bundled).links;
    return l.isEmpty ? kDefaultFollowLinks : l;
  }

  @override
  List<CatalogApp> build() {
    ref.onDispose(() {
      _timer?.cancel();
      _retry?.cancel();
      _wifi?.cancel();
    });
    final bundledJson = ref.read(bundledCatalogProvider);
    _bundled = parseCatalog(bundledJson)!;
    _listed = {for (final e in _bundled.apps) e['id']! as String};
    _bootThemes = bootCatalogThemes(bundledJson: bundledJson);
    _timer = Timer.periodic(refreshEvery, (_) => refresh());
    ref.listen(vehicleProvider.select((v) => v.wifiConnected), (was, now) {
      if (was == false && now) {
        _wifi?.cancel();
        _wifi = Timer(wifiSettle, refresh);
      }
    });
    _start();
    return CatalogStore.apps;
  }

  Future<void> _start() async {
    final cached = await _cached();
    if (!ref.mounted) return;
    _use(cached);
    await refresh();
  }

  /// The kept copy, if it is still one to trust.
  Future<CatalogDoc?> _cached() async {
    final json = PrefsService.getString(PrefsKeys.catalogJson, '');
    final doc = json.isEmpty ? null : parseCatalog(json);
    if (doc == null || !notOlder(doc, _bundled.issued)) return null;
    final sig = PrefsService.getString(PrefsKeys.catalogSig, '');
    final ok = await verifyCatalog(utf8.encode(json), sig, ref.read(catalogPublicKeyProvider));
    await (ok ? _mark(json) : PrefsService.remove(PrefsKeys.catalogVerified));
    return ok ? doc : null;
  }

  static Future<void> _mark(String json) async {
    final digest = catalogDigest(json);
    if (PrefsService.getString(PrefsKeys.catalogVerified, '') != digest) {
      await PrefsService.setString(PrefsKeys.catalogVerified, digest);
    }
  }

  /// Whether [id] is an entry of the catalogue in use as written: not one
  /// kept only because a rider has it, or put back because the code needs it.
  bool lists(String id) => _listed.contains(id);
  Set<String> _listed = const {};

  void _use(CatalogDoc? doc) {
    _bootThemes = null;
    _held = doc;
    _listed = {for (final e in (doc ?? _bundled).apps) e['id']! as String};
    CatalogStore.set(mergeCatalog(doc ?? _bundled, _bundled, remembered: rememberedApps()));
    state = CatalogStore.apps;
  }

  /// Asks for the catalogue once, and takes it if it verifies and is not
  /// older than the one in use.
  Future<void> refresh() => _look(retry: false);

  Future<void> _look({required bool retry}) async {
    final key = ref.read(catalogPublicKeyProvider);
    if (key.isEmpty) {
      logEvent('catalog', 'rejected', {'reason': 'no-key'});
      return;
    }
    if (_busy) return;
    _busy = true;
    _retry?.cancel();
    try {
      final again = await _refresh(key);
      // Once: a retry that fails too waits for the next look.
      if (again && !retry && ref.mounted) _retry = Timer(retryAfter, () => _look(retry: true));
    } finally {
      _busy = false;
    }
  }

  /// One look. True when it got nothing it could use, so it is worth
  /// trying again soon; not for an older copy, which is an answer.
  Future<bool> _refresh(String key) async {
    final platform = ref.read(platformServiceProvider);
    // The ETag only stands for the kept copy while that copy is in use. One
    // that no longer verifies (a new key, a lost signature) would otherwise
    // get a 304 for the same bytes, and the bundled copy forever.
    final etag = _held == null ? '' : PrefsService.getString(PrefsKeys.catalogEtag, '');
    final file = await _fetch(platform, kCatalogUrl, etag.isEmpty ? null : etag);
    if (!ref.mounted) return false;
    if (file.status == 304) {
      logEvent('catalog', 'unchanged', {'issued': _issued});
      return false;
    }
    final body = file.body;
    if (file.status != 200 || body == null) return _reject('unreachable', status: file.status);
    final sig = await _fetch(platform, '$kCatalogUrl.sig', null);
    if (!ref.mounted) return false;
    final signature = sig.body;
    if (sig.status != 200 || signature == null) return _reject('unreachable', status: sig.status);
    final doc = parseCatalog(body);
    if (doc == null) return _reject('parse');
    final signed = await verifyCatalog(utf8.encode(body), signature, key);
    if (!ref.mounted) return false;
    if (!signed) return _reject('signature', issued: doc.issued);
    if (!notOlder(doc, _issued)) return _reject('older', issued: doc.issued);
    await PrefsService.setString(PrefsKeys.catalogJson, body);
    await PrefsService.setString(PrefsKeys.catalogSig, signature);
    // Last: a run cut short before this leaves the new bytes unmarked, and
    // the next boot goes by the bundled copy.
    await _mark(body);
    final newEtag = file.etag;
    await (newEtag == null
        ? PrefsService.remove(PrefsKeys.catalogEtag)
        : PrefsService.setString(PrefsKeys.catalogEtag, newEtag));
    if (!ref.mounted) return false;
    _use(doc);
    logEvent('catalog', 'loaded', {'issued': doc.issued});
    return false;
  }

  static Future<({int status, String? etag, String? body})> _fetch(
    PlatformService platform,
    String url,
    String? etag,
  ) async {
    try {
      return await platform.fetchText(url, etag: etag);
    } catch (_) {
      return (status: 0, etag: null, body: null);
    }
  }

  /// Logs why a look was turned down; true for the reasons worth another
  /// look soon. `parse` is mostly a Wi-Fi login page in its place.
  bool _reject(String reason, {int? issued, int? status}) {
    logEvent('catalog', 'rejected', {'issued': ?issued, 'reason': reason, 'status': ?status});
    return reason != 'older';
  }
}
