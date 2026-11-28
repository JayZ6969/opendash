import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import 'screen_state.dart';

/// Which page the right-hand widget panel shows. Page 0 is the battery ring.
/// Two things put it back there: the scooter locking, so the battery is
/// what the rider sees first on the next unlock, and a change of session
/// (the display going to sleep or waking). Nothing else does: the page
/// stays through unlocking, setting off, stopping, parking and charging.
final widgetPageProvider = NotifierProvider<WidgetPage, int>(WidgetPage.new);

class WidgetPage extends Notifier<int> {
  static const count = 3;

  @override
  int build() {
    ref.listen(vehicleProvider.select((v) => v.locked), (_, locked) {
      if (locked) _reset('lock');
    });
    ref.listen(sessionProvider, (_, _) => _reset('session'));
    return 0;
  }

  void _reset(String cause) {
    if (state == 0) return;
    logEvent('ui', 'panel_reset', {'from': state, 'cause': cause});
    state = 0;
  }

  /// Pages wrap in either direction; the pager can be positioned on any
  /// repeated page while this provider only stores the visible page number.
  void set(int page) => state = page % count;
}
