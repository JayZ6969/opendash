import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_catalog.dart';
import '../services/analytics_logger.dart';
import '../services/platform_provider.dart';
import '../services/platform_service.dart';

/// Packages Close never reaches: OpenDash and its helper, Ola's services,
/// OTA Shield, Android's own UI.
const _own = 'in.abhijithvijayan.opendash';
const _neverCloseExact = {
  _own,
  '$_own.helper',
  'com.android.hmiserverapp',
  'com.hxmst.otablocker',
  'com.android.systemui',
};
const _neverClosePrefixes = ['com.olaelectric.', 'com.ola.'];

/// Whether Close must leave [pkg] alone: the list above, the keyboard, the
/// launcher, the app in front, and every app for the ride (projection,
/// navigation), which keeps playing under the island.
bool neverClose(
  String pkg, {
  required String? front,
  required String? ime,
  required String? launcher,
  required Iterable<CatalogApp> catalog,
}) {
  if (pkg.isEmpty) return true;
  if (_neverCloseExact.contains(pkg) || _neverClosePrefixes.any(pkg.startsWith)) return true;
  if (pkg == front || pkg == ime || pkg == launcher) return true;
  return catalog.any((a) => a.package == pkg && a.usableWhileRiding);
}

final recentAppsProvider = NotifierProvider<RecentAppsNotifier, List<RecentApp>?>(RecentAppsNotifier.new);

/// The Apps sheet's Recent row: apps brought to the front since boot, newest
/// first, that Close may reach. Null without usage access. Read only when a
/// sheet or the island's panel opens: no timer.
class RecentAppsNotifier extends Notifier<List<RecentApp>?> {
  RecentRead? _read;

  /// Android's last answer, with its keyboard and launcher.
  RecentRead? get lastRead => _read;

  /// Closed by the rider, with the time it was last brought to the front
  /// then: it shows again once it has been opened since.
  final _closed = <String, int>{};

  @override
  List<RecentApp>? build() => null;

  Future<void> refresh() async {
    RecentRead? read;
    try {
      read = await ref.read(platformServiceProvider).recentApps();
    } catch (_) {
      read = null;
    }
    if (!ref.mounted) return;
    _read = read;
    _publish();
    logEvent('apps', 'recent', {'n': state?.length});
  }

  List<RecentApp> top(int n) => (state ?? const <RecentApp>[]).take(n).toList();

  bool _protected(String pkg) {
    String? front;
    try {
      front = ref.read(platformServiceProvider).foregroundPackage();
    } catch (_) {}
    return neverClose(pkg, front: front, ime: _read?.ime, launcher: _read?.launcher, catalog: appCatalog);
  }

  void _publish() {
    final read = _read;
    if (read == null) {
      state = null;
      return;
    }
    final apps = [...read.apps]..sort((a, b) => b.at.compareTo(a.at));
    state = [
      for (final a in apps)
        if (!_protected(a.package) && (_closed[a.package] == null || a.at > _closed[a.package]!)) a,
    ];
  }

  Future<int> _close(String pkg) async {
    if (_protected(pkg)) return 0;
    final at = state?.where((a) => a.package == pkg).firstOrNull?.at ?? 0;
    _closed[pkg] = at;
    try {
      await ref.read(platformServiceProvider).closeApp(pkg);
    } catch (_) {}
    return 1;
  }

  Future<void> close(String pkg) async {
    final n = await _close(pkg);
    if (!ref.mounted) return;
    _publish();
    if (n > 0) logEvent('apps', 'clear', {'count': n});
  }

  Future<void> closeAll() async {
    var n = 0;
    for (final a in [...?state]) {
      n += await _close(a.package);
    }
    if (!ref.mounted) return;
    _publish();
    logEvent('apps', 'clear', {'count': n});
  }
}
