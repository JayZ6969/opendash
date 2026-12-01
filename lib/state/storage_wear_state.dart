import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../services/storage_wear.dart';
import 'terms.dart';
import 'theme_offer.dart';
import 'whats_new.dart';

/// The head unit's eMMC as it last reported itself (`StorageWear`): read
/// [firstAfter] the start and every [every] after; null until then.
final storageWearProvider = NotifierProvider<StorageWearNotifier, StorageWear?>(StorageWearNotifier.new);

class StorageWearNotifier extends Notifier<StorageWear?> {
  static const firstAfter = Duration(seconds: 30);
  static const every = Duration(hours: 6);

  /// Tests stand in for sysfs.
  static Future<StorageWear> Function() read = StorageWear.read;

  Timer? _timer;

  @override
  StorageWear? build() {
    ref.onDispose(() => _timer?.cancel());
    _timer = Timer(firstAfter, () {
      _read();
      _timer = Timer.periodic(every, (_) => _read());
    });
    return null;
  }

  Future<void> _read() async {
    try {
      final w = await read();
      if (!ref.mounted) return;
      state = w;
    } catch (_) {}
  }
}

/// The spare-block level a card is owed for: 2 (80 % of the spare blocks
/// used) or 3 (nearly none left), and only once per level. "Past its rated
/// life" alone gets no card: the owner's scooter read so at three years
/// with its spares untouched, and a rider can do nothing about it, so it
/// is a line in Diagnostics → Storage, not an alarm.
final storageWarningProvider = NotifierProvider<StorageWarning, int?>(StorageWarning.new);

class StorageWarning extends Notifier<int?> {
  @override
  int? build() {
    final level = ref.watch(storageWearProvider.select((w) => w?.preEol));
    if (level == null || level < 2 || level > 3) return null;
    return level > PrefsService.getInt(PrefsKeys.storageWarned, 0) ? level : null;
  }

  void gotIt() {
    final level = state;
    if (level == null) return;
    PrefsService.setInt(PrefsKeys.storageWarned, level);
    logEvent('storage', 'warning_ack', {'pre_eol': level});
    state = null;
  }
}

/// [storageWarningProvider] where a card about the head unit may come up:
/// home, calm, after the terms, What's new and a theme offer.
final storageWarningShownProvider = Provider<int?>((ref) {
  final level = ref.watch(storageWarningProvider);
  if (level == null || ref.watch(termsPendingProvider)) return null;
  if (ref.watch(whatsNewPendingProvider) != null || ref.watch(themeOfferShownProvider) != null) return null;
  return ref.watch(homeCalmProvider) ? level : null;
});
