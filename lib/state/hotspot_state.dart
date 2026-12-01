import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/mock_platform_service.dart';
import '../services/platform_provider.dart';
import '../services/platform_service.dart';
import 'access_state.dart';
import 'apps_state.dart';
import 'riding_lockout.dart';
import 'toast_state.dart';

/// True while a switch of the hotspot is waiting on Android.
final hotspotProvider = NotifierProvider<HotspotNotifier, bool>(HotspotNotifier.new);

/// The status bar's hotspot icon and the shade's card: a tap switches the
/// scooter's hotspot, a long press opens Android's hotspot page.
///
/// Android has no public call for the switch (`Hotspot.kt`). It needs
/// "Modify system settings" (`Access.hotspot`), asked for at each tap until
/// it is on, and then the switch goes ahead; where Android refuses anyway, its own page,
/// which has the switch, opens instead.
class HotspotNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// [retry]: the switch after the access was just granted. Refused for
  /// the access again then, it is not asked a second time: Android's page.
  Future<void> toggle(String from, {bool retry = false}) async {
    if (state) return;
    if (refuseUnlessStopped(ref, ref.read(vehicleProvider), 'hotspot', 'Stop to switch the hotspot')) return;
    final on = !ref.read(vehicleProvider).hotspotOn;
    final platform = ref.read(platformServiceProvider);
    state = true;
    final HotspotSwitch result;
    try {
      result = await tracedPlatformCall('setHotspot', () => platform.setHotspot(on));
    } finally {
      if (ref.mounted) state = false;
    }
    if (!ref.mounted) return;
    logEvent('hotspot', 'toggle', {'on': on, 'from': from, 'result': result.name, 'retry': retry});
    switch (result) {
      case HotspotSwitch.ok:
        // Off the scooter nothing broadcasts the change.
        if (platform is MockPlatformService) ref.read(vehicleProvider.notifier).setHotspot(on);
        ref.read(toastProvider.notifier).show(on ? 'Turning hotspot on' : 'Hotspot off');
      case HotspotSwitch.noAccess when retry:
        openPage();
      case HotspotSwitch.noAccess:
        // Asked every time until it is on: "Not now" decides only this tap.
        await ref.read(accessProvider.notifier).ask(
          title: 'Switch the hotspot from here',
          accesses: const [Access.hotspot],
          required: const {Access.hotspot},
          all: true,
          scope: 'hotspot',
          then: () {
            // Granted: switch, once. Still refused: Android's page.
            if (ref.read(accessProvider).has(Access.hotspot)) toggle(from, retry: true);
          },
        );
      case HotspotSwitch.failed:
        openPage();
    }
  }

  /// Android's hotspot page: the switch, the name and the password. Behind
  /// the passcode, as from Settings → Connectivity.
  void openPage() => ref.read(appManagerProvider.notifier).openSystemPage('hotspot', 'Hotspot');
}
