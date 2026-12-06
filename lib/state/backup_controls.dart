import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';

/// An on-screen stand-in for a handlebar switch that has stopped working.
/// Each one drives the lamp with the scooter's own light commands, which
/// the handlebar switch knows nothing about, so the two can disagree: off
/// until the rider turns it on, and best turned off once the switch is
/// repaired.
enum BackupControl {
  highBeam('High beam', 'A high beam key on the island and in the quick controls');

  const BackupControl(this.label, this.caption);
  final String label;
  final String caption;
}

final backupControlsProvider = NotifierProvider<BackupControls, Set<BackupControl>>(BackupControls.new);

/// Settings → Riding → Backup controls: which ones are on. The scooter's,
/// not a rider's (a broken switch is broken for everyone), kept as a list
/// of names. Off for everyone until turned on, existing installs too.
class BackupControls extends Notifier<Set<BackupControl>> {
  /// What a new container starts with in a test of the keys themselves.
  @visibleForTesting
  static Set<BackupControl>? debugInitial;

  @override
  Set<BackupControl> build() {
    if (debugInitial case final d?) return {...d};
    final names = PrefsService.getString(PrefsKeys.backupControls, '').split(',');
    return {
      for (final c in BackupControl.values)
        if (names.contains(c.name)) c,
    };
  }

  bool isOn(BackupControl c) => state.contains(c);

  void set(BackupControl c, bool on) {
    if (state.contains(c) == on) return;
    logSettingsChange('backup_${c.name}', !on, on);
    state = {...state.where((x) => x != c), if (on) c};
    PrefsService.setString(PrefsKeys.backupControls, [for (final x in BackupControl.values) if (state.contains(x)) x.name].join(','));
  }
}
