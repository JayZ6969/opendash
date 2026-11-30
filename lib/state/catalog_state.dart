import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_catalog.dart';
import '../models/catalog_bundled.g.dart';
import '../models/catalog_format.dart';
import '../services/analytics_logger.dart';
import '../services/platform_provider.dart';
import '../services/platform_service.dart';
import '../services/prefs_service.dart';

/// The key a fetched catalogue must be signed with. Empty in a build that
/// was given none, which then keeps to the copy it carries.
final catalogPublicKeyProvider = Provider<String>((_) => kCatalogPublicKey);

/// The catalogue the build carries: what is shown until a signed one is
/// kept, and the oldest one that may replace it. Tests override it.
final bundledCatalogProvider = Provider<String>((_) => kBundledCatalogJson);

/// The apps OpenDash offers, as [appCatalog] has them.
final catalogProvider = NotifierProvider<CatalogNotifier, List<CatalogApp>>(CatalogNotifier.new);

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
/// [refreshEvery].
class CatalogNotifier extends Notifier<List<CatalogApp>> {
  static const refreshEvery = Duration(hours: 6);

  late CatalogDoc _bundled;

  Timer? _timer;
  bool _busy = false;

  /// The catalogue in use when it is not the bundled one.
  CatalogDoc? _held;

  int get _issued => max(_held?.issued ?? 0, _bundled.issued);

  @override
  List<CatalogApp> build() {
    ref.onDispose(() => _timer?.cancel());
    _bundled = parseCatalog(ref.read(bundledCatalogProvider))!;
    _timer = Timer.periodic(refreshEvery, (_) => refresh());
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
    return ok ? doc : null;
  }

  void _use(CatalogDoc? doc) {
    _held = doc;
    CatalogStore.set(mergeCatalog(doc ?? _bundled, _bundled, remembered: rememberedApps()));
    state = CatalogStore.apps;
  }

  /// Asks for the catalogue once, and takes it if it verifies and is not
  /// older than the one in use.
  Future<void> refresh() async {
    final key = ref.read(catalogPublicKeyProvider);
    if (key.isEmpty) {
      logEvent('catalog', 'rejected', {'reason': 'no-key'});
      return;
    }
    if (_busy) return;
    _busy = true;
    try {
      await _refresh(key);
    } finally {
      _busy = false;
    }
  }

  Future<void> _refresh(String key) async {
    final platform = ref.read(platformServiceProvider);
    // The ETag only stands for the kept copy while that copy is in use. One
    // that no longer verifies (a new key, a lost signature) would otherwise
    // get a 304 for the same bytes, and the bundled copy forever.
    final etag = _held == null ? '' : PrefsService.getString(PrefsKeys.catalogEtag, '');
    final file = await _fetch(platform, kCatalogUrl, etag.isEmpty ? null : etag);
    if (!ref.mounted) return;
    if (file.status == 304) {
      logEvent('catalog', 'unchanged', {'issued': _issued});
      return;
    }
    final body = file.body;
    if (file.status != 200 || body == null) return _reject('unreachable', status: file.status);
    final sig = await _fetch(platform, '$kCatalogUrl.sig', null);
    if (!ref.mounted) return;
    final signature = sig.body;
    if (sig.status != 200 || signature == null) return _reject('unreachable', status: sig.status);
    final doc = parseCatalog(body);
    if (doc == null) return _reject('parse');
    final signed = await verifyCatalog(utf8.encode(body), signature, key);
    if (!ref.mounted) return;
    if (!signed) return _reject('signature', issued: doc.issued);
    if (!notOlder(doc, _issued)) return _reject('older', issued: doc.issued);
    await PrefsService.setString(PrefsKeys.catalogJson, body);
    await PrefsService.setString(PrefsKeys.catalogSig, signature);
    final newEtag = file.etag;
    await (newEtag == null
        ? PrefsService.remove(PrefsKeys.catalogEtag)
        : PrefsService.setString(PrefsKeys.catalogEtag, newEtag));
    if (!ref.mounted) return;
    _use(doc);
    logEvent('catalog', 'loaded', {'issued': doc.issued});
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

  void _reject(String reason, {int? issued, int? status}) =>
      logEvent('catalog', 'rejected', {'issued': ?issued, 'reason': reason, 'status': ?status});
}
