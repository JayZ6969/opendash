import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/diagnostics_methods.dart';
import '../services/prefs_service.dart';
import '../services/recovery_service.dart';

final diagnosticsAbsentProvider = NotifierProvider<DiagnosticsAbsent, Set<String>>(DiagnosticsAbsent.new);

/// The `diagnostics_server` methods ([DiagMethod]) this scooter's software
/// answered UNIMPLEMENTED, remembered per MoveOS version so a feature that
/// needs one is never offered on it, and comes back with an update that
/// adds it. Learned only from that answer, never by probing.
class DiagnosticsAbsent extends Notifier<Set<String>> {
  static String keyFor(String moveOs) => 'diagAbsent:$moveOs';

  final _unfiled = <String>{};

  @override
  Set<String> build() {
    recoveryService.onAbsent = markAbsent;
    ref.onDispose(() {
      if (recoveryService.onAbsent == markAbsent) recoveryService.onAbsent = null;
    });
    // Learned before the version was known: filed under it once it is.
    // Another version starts from its own record: an update may add it.
    ref.listen(vehicleProvider.select((v) => v.moveOsVersion), (_, version) {
      final stored = _load(version);
      final next = {...stored, ..._unfiled};
      if (version.isNotEmpty) {
        if (next.length != stored.length) _store(version, next);
        _unfiled.clear();
      }
      _apply(next);
    });
    final version = ref.read(vehicleProvider).moveOsVersion;
    // Startup recovery can run before the vehicle reports its software
    // version, so use the conservative union until discovery completes.
    final initial = version.isEmpty ? _loadAnyVersion() : _load(version);
    recoveryService.executeAbsent = initial.contains(DiagMethod.execute);
    return initial;
  }

  void markAbsent(String method) {
    if (state.contains(method)) return;
    final next = {...state, method};
    final version = ref.read(vehicleProvider).moveOsVersion;
    logEvent('diag', 'method_absent', {'method': method, 'moveos': version});
    if (version.isNotEmpty) {
      _store(version, next);
    } else {
      _unfiled.add(method);
    }
    _apply(next);
  }

  void _apply(Set<String> next) {
    recoveryService.executeAbsent = next.contains(DiagMethod.execute);
    state = next;
  }

  Set<String> _load(String version) {
    if (version.isEmpty) return const {};
    final raw = PrefsService.getString(keyFor(version), '');
    return {...raw.split(',').where((m) => m.isNotEmpty)};
  }

  Set<String> _loadAnyVersion() => {
        for (final key in PrefsService.keysStartingWith('diagAbsent:'))
          ...PrefsService.getString(key, '').split(',').where((m) => m.isNotEmpty),
      };

  void _store(String version, Set<String> methods) => PrefsService.setString(keyFor(version), (methods.toList()..sort()).join(','));
}
