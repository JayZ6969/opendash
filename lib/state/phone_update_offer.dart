import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import 'ota_state.dart';
import 'screen_state.dart';
import 'whats_new.dart';

/// The build whose card was answered during this stop in Park, or null.
/// "Later" (or "Install now", whatever Android's installer then says) puts
/// it away until the scooter leaves Park, unlocked: the next stop in Park
/// brings it back. The bell and the Updates row keep saying it waits.
final phoneUpdateOfferProvider = NotifierProvider<PhoneUpdateOffer, int?>(PhoneUpdateOffer.new);

class PhoneUpdateOffer extends Notifier<int?> {
  @override
  int? build() {
    ref.listen(vehicleProvider.select((v) => !v.locked && v.vehicleState == VehicleState.parked), (_, parked) {
      if (!parked && state != null) state = null;
    });
    return null;
  }

  void later(int build) {
    logEvent('selfupdate', 'phone_card', {'build': build, 'answer': 'later'});
    state = build;
  }

  /// The install's own gates, passcode and Android's confirmation follow.
  void install(int build) {
    logEvent('selfupdate', 'phone_card', {'build': build, 'answer': 'install'});
    state = build;
    ref.read(otaProvider.notifier).startInstall();
  }
}

/// An update the phone sent, verified and ready, that the card would show
/// now: in Park on our own home screen, unlocked, proven stopped and calm
/// (`homeCalmProvider`), not skipped, not answered during this stop. Gone
/// once it is installing, installed or replaced.
final phoneUpdateCardProvider = Provider<OtaRelease?>((ref) {
  final ota = ref.watch(otaProvider);
  final release = ota.release;
  if (ota.status != OtaStatus.ready || !ota.fromPhone || release == null || !ota.offered) return null;
  if (ref.watch(phoneUpdateOfferProvider) == release.build) return null;
  if (ref.watch(screenStateProvider) != ScreenState.parked) return null;
  return ref.watch(homeCalmProvider) ? release : null;
});
