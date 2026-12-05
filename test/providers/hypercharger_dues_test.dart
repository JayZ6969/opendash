import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/providers/vehicle_provider.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/prefs_service.dart';

import '../helpers/stock.dart';

class _Harness {
  _Harness({String build = 'gen1-moveos4-4.6.14', this.answer = 'always_allow'}) {
    container = ProviderContainer(overrides: [
      vehicleProvider.overrideWith(() => AidlVehicleNotifier(
            identity: stockIdentity(build),
            events: events.stream,
            invoke: (method, args) async {
              if (method == 'hyperChargePaymentStatus') {
                asked++;
                return pending == null ? answer : await pending!.future;
              }
              if (method == 'sendHyperChargerDueStatus') dues.add(args! as int);
              return true;
            },
          )),
    ]);
  }

  final events = StreamController<dynamic>();
  String? answer;
  Completer<String?>? pending;
  var asked = 0;
  final dues = <int>[];
  late final ProviderContainer container;

  AidlVehicleNotifier get notifier => container.read(vehicleProvider.notifier) as AidlVehicleNotifier;

  Future<void> status(int s) async {
    notifier.onEvent({'_connected': true, 'INT_BOOST_HYPER_CHARGE_STATUS': s});
    await pumpEventQueue();
  }

  void dispose() {
    container.dispose();
    events.close();
  }
}

List<Map<String, Object?>> _events(String evt) => AnalyticsLogger.instance.recent('hpms', evt);

void main() {
  setUp(() {
    AnalyticsLogger.instance.resetForTest();
    PrefsService.resetForTest();
  });

  test('a hyper or boost charger asks the profile service, and an allowed session is told paid', () async {
    for (final allowed in ['always_allow', 'always_allow_PrivateBC', 'true2_showFTUX', 'true2_hideFTUX', 'offline_true']) {
      final h = _Harness(answer: allowed);
      await h.status(2);
      expect(h.asked, 1, reason: allowed);
      expect(h.dues, [2], reason: allowed);
      h.dispose();
    }
    expect(_events('payment_answer').map((e) => (e['data']! as Map)['answer']).toSet(),
        {'always_allow', 'always_allow_PrivateBC', 'true2_showFTUX', 'true2_hideFTUX', 'offline_true'});
  });

  test('a blocked or failed answer tells the vehicle nothing; an unknown answer is not logged as text', () async {
    for (final blocked in ['offline_false', 'false', null, 'something private']) {
      final h = _Harness(answer: blocked);
      await h.status(1);
      expect(h.asked, 1);
      expect(h.dues, isEmpty, reason: '$blocked');
      h.dispose();
    }
    final logged = _events('payment_answer').map((e) => (e['data']! as Map)['answer']).toList();
    expect(logged, ['offline_false', 'other', null, 'other']);
  });

  test('asked once per session; the end of a paid session clears the status, once', () async {
    final h = _Harness();
    await h.status(2);
    await h.status(2);
    expect(h.asked, 1);
    await h.status(0);
    await h.status(0);
    await h.status(0);
    await h.status(0);
    expect(h.dues, [2, 0]);
    await h.status(1);
    expect(h.asked, 2);
    expect(h.dues, [2, 0, 2]);
    h.dispose();
  });

  test('a slow charger and the first report after start say nothing on 4.6.14', () async {
    final h = _Harness();
    await h.status(0);
    expect(h.asked, 0);
    expect(h.dues, isEmpty);
    h.dispose();
  });

  test('MoveOS 5 asks at its ordinary charger (3) too, as its dashboard does', () async {
    final h = _Harness(build: 'gen1-moveos5-5.0.2');
    await h.status(3);
    expect(h.asked, 1);
    expect(h.dues, [2]);
    h.dispose();
  });

  test('an answer that comes after the session ended is not sent', () async {
    final h = _Harness()..pending = Completer<String?>();
    await h.status(2);
    await h.status(0);
    h.pending!.complete('always_allow');
    await pumpEventQueue();
    expect(h.dues, isEmpty);
    h.dispose();
  });
}
