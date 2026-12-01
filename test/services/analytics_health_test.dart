import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/analytics_health.dart';
import 'package:opendash/services/analytics_logger.dart';

void main() {
  setUp(() => AnalyticsLogger.instance.resetForTest());

  List<Map<String, Object?>> samples() => AnalyticsLogger.instance.recent('app', 'memory');

  test('parses the four meminfo lines into MiB', () {
    final parsed = AnalyticsHealthSampler.parseMeminfo([
      'MemTotal:        2957660 kB',
      'MemFree:          123456 kB',
      'MemAvailable:    1048576 kB',
      'Cached:           524288 kB',
      'SwapFree:         262144 kB',
      'garbage line',
    ]);
    expect(parsed, {'MemTotal': 2888, 'MemAvailable': 1024, 'Cached': 512, 'SwapFree': 256});
  });

  test('emits one app.memory per period with populated fields and feeds the heartbeat cache', () async {
    final tmp = await Directory.systemTemp.createTemp('opendash-meminfo-');
    addTearDown(() => tmp.delete(recursive: true));
    final meminfo = File('${tmp.path}/meminfo');
    await meminfo.writeAsString('MemTotal: 3000000 kB\nMemAvailable: 400000 kB\nSwapFree: 100000 kB\nCached: 900000 kB\n');
    // No smaps read here: on Linux the real /proc/self/smaps exists, and
    // its background read landed in a later test (CI, 2026-12-01).
    final s = AnalyticsHealthSampler(
      meminfoPath: meminfo.path,
      mapEvery: 0,
      rss: () => 150 * 1024 * 1024,
      maxRss: () => 210 * 1024 * 1024,
    );
    s.sample();
    final data = samples().single['data'] as Map;
    expect(data['rss_mb'], 150);
    expect(data['max_rss_mb'], 210);
    expect(data['system_mem_total_mb'], 2929);
    expect(data['system_mem_available_mb'], 390);
    expect(data['swap_free_mb'], 97);
    expect(data['cached_mb'], 878);
    expect(AnalyticsLogger.instance.context['free_ram_mb'], 390);
  });

  test('a missing /proc/meminfo degrades to nulls and still emits', () async {
    final s = AnalyticsHealthSampler(meminfoPath: '/nonexistent/meminfo', mapEvery: 0, rss: () => 1 << 20, maxRss: () => 2 << 20);
    s.sample();
    final data = samples().single['data'] as Map;
    expect(data['rss_mb'], 1);
    expect(data['system_mem_available_mb'], isNull);
    expect(data['swap_free_mb'], isNull);
  });

  test('samples on its period and not while logging is off', () {
    fakeAsync((async) {
      final s = AnalyticsHealthSampler(period: const Duration(seconds: 15), meminfoPath: '/nonexistent', mapEvery: 0, rss: () => 0, maxRss: () => 0)..start();
      async.elapse(const Duration(seconds: 46));
      expect(samples().length, 3);
      AnalyticsLogger.instance.setEnabled(false);
      async.elapse(const Duration(seconds: 30));
      expect(samples().length, 3);
      s.stop();
    });
  });

  test('status gives anonymous and file pages, swap and threads', () {
    expect(
      AnalyticsHealthSampler.parseStatus([
        'Name:\tn.opendash',
        'VmRSS:\t  996352 kB',
        'RssAnon:\t  901120 kB',
        'RssFile:\t   94208 kB',
        'VmSwap:\t  204800 kB',
        'Threads:\t83',
      ]),
      {'RssAnon': 880, 'RssFile': 92, 'VmSwap': 200, 'Threads': 83},
    );
  });

  test('smaps is summed by owner, and only anonymous names are listed', () {
    const smaps = '''
7000000000-7010000000 rw-p 00000000 00:00 0                              [anon:dart-heap]
Size:             262144 kB
Rss:              614400 kB
Swap:               2048 kB
7010000000-7011000000 rw-p 00000000 00:00 0                              [anon:libc_malloc]
Rss:              102400 kB
Swap:                  0 kB
7012000000-7013000000 rw-p 00000000 00:00 0                              [anon:dalvik-main space (region space)]
Rss:               20480 kB
7014000000-7015000000 rw-s 00000000 00:0d 1234                           /dev/kgsl-3d0
Rss:               40960 kB
7016000000-7017000000 r-xp 00000000 fd:00 999                            /data/app/x/lib/arm64/libflutter.so
Rss:               30720 kB
7018000000-7019000000 rw-p 00000000 00:00 0
Rss:                5120 kB
701a000000-701b000000 rw-p 00000000 00:00 0                              [anon:stack_and_tls:123]
Rss:                1024 kB
''';
    final s = AnalyticsHealthSampler.summarizeSmaps(smaps);
    expect(s['maps'], 7);
    expect(s['dart_mb'], 600);
    expect(s['dart_swap_mb'], 2);
    expect(s['malloc_mb'], 100);
    expect(s['java_mb'], 20);
    expect(s['gpu_mb'], 40);
    expect(s['file_mb'], 30);
    expect(s['anon_mb'], 5);
    expect(s['stack_mb'], 1);
    expect(s.containsKey('malloc_swap_mb'), isFalse, reason: 'under 1 MiB of swap is left out');
    final top = s['top'] as List;
    expect(top.first, '[anon:dart-heap]:600');
    expect(top.any((t) => (t as String).startsWith('/')), isFalse, reason: 'a file path is never logged');
  });

  test('a sample carries the /proc/self figures when they can be read', () async {
    final tmp = await Directory.systemTemp.createTemp('opendash-procself-');
    addTearDown(() => tmp.delete(recursive: true));
    await File('${tmp.path}/status').writeAsString('RssAnon:\t 204800 kB\nRssFile:\t 10240 kB\nVmSwap:\t 0 kB\nThreads:\t 61\n');
    final fd = await Directory('${tmp.path}/fd').create();
    for (var i = 0; i < 3; i++) {
      await File('${fd.path}/$i').writeAsString('');
    }
    final s = AnalyticsHealthSampler(meminfoPath: '/nonexistent', procSelf: tmp.path, mapEvery: 0, rss: () => 0, maxRss: () => 0);
    s.sample();
    final data = samples().single['data'] as Map;
    expect(data['rss_anon_mb'], 200);
    expect(data['rss_file_mb'], 10);
    expect(data['swap_mb'], 0);
    expect(data['threads'], 61);
    expect(data['fds'], 3);
  });

  test('app.memory_map comes from smaps on a background isolate', () async {
    final tmp = await Directory.systemTemp.createTemp('opendash-procself-');
    addTearDown(() => tmp.delete(recursive: true));
    await File('${tmp.path}/smaps').writeAsString('7000000000-7010000000 rw-p 00000000 00:00 0 [anon:dart-heap]\nRss: 10240 kB\n');
    final s = AnalyticsHealthSampler(meminfoPath: '/nonexistent', procSelf: tmp.path, rss: () => 0, maxRss: () => 0);
    await s.sampleMap();
    final map = AnalyticsLogger.instance.recent('app', 'memory_map').single['data'] as Map;
    expect(map['dart_mb'], 10);
  });
}
