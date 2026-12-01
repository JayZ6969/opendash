// Soak run of the real CAN client against tool/soak/can_server.dart: the
// gRPC session (rotated every 15 s as on the scooter), the decode and,
// with SOAK_BUSLOG=1, the bus log writing to a temporary folder. Prints the
// process RSS as it goes; nothing is asserted.
//
//   dart run tool/soak/can_server.dart <bus.jsonl> 50999 1000 &
//   SOAK_PORT=50999 SOAK_MINUTES=10 SOAK_BUSLOG=1 flutter test tool/soak/can_soak_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/analytics_logger.dart';
import 'package:opendash/services/can_link.dart';
import 'package:opendash/services/can_session.dart';

void main() {
  final env = Platform.environment;
  final port = int.tryParse(env['SOAK_PORT'] ?? '');
  final minutes = int.tryParse(env['SOAK_MINUTES'] ?? '') ?? 5;

  test('soak', () async {
    final events = <String, int>{};
    final link = CanLink(
      source: () => openCanSession('127.0.0.1', port!),
      emit: (e) => events[e.runtimeType.toString()] = (events[e.runtimeType.toString()] ?? 0) + 1,
    );
    Directory? dir;
    if (env['SOAK_BUSLOG'] == '1') {
      dir = Directory.systemTemp.createTempSync('soak-bus');
      link.handle(CanBusLogStart(header: const {'soak': true}, directoryPath: dir.path));
    }
    link.start();
    final end = DateTime.now().add(Duration(minutes: minutes));
    var n = 0;
    while (DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(seconds: 15));
      n++;
      if (env['SOAK_TRIGGER'] == '1' && n % 8 == 0) {
        link.handle(CanBusLogTrigger('command', AnalyticsLogger.instance.monoMicros));
      }
      // ignore: avoid_print
      print('t=${n * 15}s rss_mb=${ProcessInfo.currentRss >> 20} events=$events');
    }
    await link.dispose();
    dir?.deleteSync(recursive: true);
  }, skip: port == null ? 'set SOAK_PORT' : false, timeout: Timeout(Duration(minutes: minutes + 2)));
}
