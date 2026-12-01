// A stand-in diagnostics_server for soak runs: replays a bus log's frames
// on CanDumpStream (and ReadCanStream) at a fixed rate, forever, so the real
// client can be watched for growth over many sessions.
//
//   dart run tool/soak/can_server.dart <bus-*.jsonl> <port> [frames_per_s]
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:grpc/grpc.dart';

class _WifiCan extends Service {
  _WifiCan(this.frames, this.rate) {
    $addMethod(ServiceMethod<List<int>, List<int>>('Init', _init, false, false, _b, _b));
    $addMethod(ServiceMethod<List<int>, List<int>>('ReadCanStream', _stream, false, true, _b, _b));
    $addMethod(ServiceMethod<List<int>, List<int>>('CanDumpStream', _stream, false, true, _b, _b));
  }

  final List<Uint8List> frames;
  final int rate;
  int sessions = 0;
  int open = 0;

  static List<int> _b(List<int> b) => b;

  @override
  String get $name => 'wifican.WifiCanRpc';

  Future<List<int>> _init(ServiceCall call, Future<List<int>> request) async {
    await request;
    sessions++;
    return const [0x08, 0x01];
  }

  Stream<List<int>> _stream(ServiceCall call, Future<List<int>> request) async* {
    await request;
    open++;
    try {
      const tickMs = 10;
      final perTick = (rate * tickMs / 1000).ceil();
      var i = 0;
      final sw = Stopwatch()..start();
      var sent = 0;
      while (!call.isCanceled) {
        final due = sw.elapsedMilliseconds * rate ~/ 1000;
        while (sent < due) {
          final f = frames[i];
          i = (i + 1) % frames.length;
          sent++;
          yield [0x0a, f.length, ...f];
        }
        await Future<void>.delayed(const Duration(milliseconds: tickMs));
        if (perTick == 0) break;
      }
    } finally {
      open--;
    }
  }
}

Future<void> main(List<String> args) async {
  final frames = <Uint8List>[];
  for (final line in File(args[0]).readAsLinesSync()) {
    final m = jsonDecode(line) as Map<String, Object?>;
    final f = m['f'];
    if (f is! String) continue;
    final id = int.parse(f, radix: 16);
    final d = m['d'] as String;
    final out = Uint8List(16);
    out[0] = (id >> 24) & 0xff;
    out[1] = (id >> 16) & 0xff;
    out[2] = (id >> 8) & 0xff;
    out[3] = id & 0xff;
    out[4] = (m['n'] as int?) ?? 8;
    for (var k = 0; k < 8; k++) {
      out[8 + k] = int.parse(d.substring(k * 2, k * 2 + 2), radix: 16);
    }
    frames.add(out);
    if (frames.length >= 200000) break;
  }
  final port = int.parse(args[1]);
  final rate = args.length > 2 ? int.parse(args[2]) : 1000;
  final service = _WifiCan(frames, rate);
  final server = Server.create(services: [service]);
  await server.serve(address: '127.0.0.1', port: port);
  stdout.writeln('serving ${frames.length} frames at $rate/s on $port');
  Timer.periodic(const Duration(seconds: 30), (_) {
    stdout.writeln('server sessions=${service.sessions} open_streams=${service.open} rss_mb=${ProcessInfo.currentRss >> 20}');
  });
}
