import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'analytics_logger.dart';
import 'memory_stats.dart';
import 'storage_wear.dart';

/// `app.memory` every [period]: our RSS from `dart:io` and the system's
/// headroom from `/proc/meminfo` (world-readable, no permission). A HOME
/// app that runs for hours on a 3 GB head unit needs both: RSS that never
/// plateaus is a leak, `MemAvailable` near zero means the low-memory
/// killer is close. The latest `MemAvailable` is also cached for the
/// heartbeat's `free_ram_mb`, so the 1 Hz snapshots carry coarse memory
/// context without reading `/proc` at 1 Hz.
///
/// RSS alone could not say what grew when OpenDash went from 180 MB to
/// 1 GB overnight on 2026-11-30 and starved the head unit (HHMIS died
/// three times, once mid-ride): each sample also carries anonymous vs
/// file pages, swap, threads and open files from `/proc/self`, and every
/// [mapEvery] samples `app.memory_map` sums `/proc/self/smaps` by owner,
/// read on a background isolate. In a release build the Dart heap's
/// mappings have no name (only `dart-zone` and `dart-code` do; seen on the
/// API 29 emulator), so `anon_mb` is mostly the Dart heap, `malloc_mb` the
/// engine's and plugins' native memory, `java_mb` ART's, `gpu_mb` the
/// graphics driver's.
class AnalyticsHealthSampler {
  AnalyticsHealthSampler({
    this.period = const Duration(seconds: 15),
    this.meminfoPath = '/proc/meminfo',
    this.procSelf = '/proc/self',
    this.mapEvery = 20,
    this.wearEvery = 1440,
    int Function()? rss,
    int Function()? maxRss,
  })  : _rss = rss ?? (() => ProcessInfo.currentRss),
        _maxRss = maxRss ?? (() => ProcessInfo.maxRss);

  static const _wanted = {'MemTotal', 'MemAvailable', 'SwapFree', 'Cached'};

  final Duration period;
  final String meminfoPath;
  final String procSelf;

  /// `app.memory_map` every this many samples (5 min at 15 s); 0 never.
  final int mapEvery;

  /// `storage.wear` (`StorageWear`) at the first sample and every this
  /// many after (6 h at 15 s); 0 never. A pulled log then says how worn the
  /// head unit's eMMC is and how fast it is being written.
  final int wearEvery;
  int _wearSamples = 0;
  int _samples = 0;
  bool _mapping = false;
  final int Function() _rss;
  final int Function() _maxRss;
  Timer? _timer;

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(period, (_) => sample());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// One sample, kept for Diagnostics → Memory; logged unless logging is
  /// off. The read is
  /// synchronous: `/proc/meminfo` is a few hundred bytes of kernel memory,
  /// cheaper than a trip through the IO thread, and the cadence is 15 s.
  void sample() {
    try {
      final mem = _readMeminfo();
      final available = mem['MemAvailable'];
      if (available != null) AnalyticsLogger.instance.context['free_ram_mb'] = available;
      final status = _readStatus();
      final data = <String, Object?>{
        'rss_mb': _mb(_safe(_rss)),
        'max_rss_mb': _mb(_safe(_maxRss)),
        'rss_anon_mb': status['RssAnon'],
        'rss_file_mb': status['RssFile'],
        'swap_mb': status['VmSwap'],
        'threads': status['Threads'],
        'fds': _countFds(),
        'system_mem_total_mb': mem['MemTotal'],
        'system_mem_available_mb': available,
        'swap_free_mb': mem['SwapFree'],
        'cached_mb': mem['Cached'],
      };
      MemoryStats.instance.add(AnalyticsLogger.instance.monoMicros, data);
      logEvent('app', 'memory', data);
    } catch (e) {
      debugPrint('[analytics] memory sample failed: $e');
    }
    if (mapEvery > 0 && _samples++ % mapEvery == 0) unawaited(sampleMap());
    if (wearEvery > 0 && _wearSamples++ % wearEvery == 0) {
      unawaited(StorageWear.read().then((w) => logEvent('storage', 'wear', w.toLog()), onError: (_) {}));
    }
  }

  /// `app.memory_map`: `/proc/self/smaps` summed by owner, on a background
  /// isolate (a few thousand mappings: too much for the frame thread).
  /// Nothing when the file cannot be read.
  Future<void> sampleMap() async {
    if (_mapping) return;
    final path = '$procSelf/smaps';
    if (!File(path).existsSync()) return;
    _mapping = true;
    try {
      final summary = await Isolate.run(() => summarizeSmaps(File(path).readAsStringSync()));
      MemoryStats.instance.setMap(AnalyticsLogger.instance.monoMicros, summary);
      logEvent('app', 'memory_map', summary);
    } catch (e) {
      debugPrint('[analytics] memory map failed: $e');
    } finally {
      _mapping = false;
    }
  }

  Map<String, int> _readStatus() {
    try {
      final file = File('$procSelf/status');
      if (!file.existsSync()) return const {};
      return parseStatus(file.readAsLinesSync());
    } catch (_) {
      return const {};
    }
  }

  /// Open file descriptors: a socket or file left open on every reconnect
  /// shows here long before it shows in memory.
  int? _countFds() {
    try {
      final dir = Directory('$procSelf/fd');
      return dir.existsSync() ? dir.listSync().length : null;
    } catch (_) {
      return null;
    }
  }

  /// `RssAnon:   12345 kB` -> MiB, and `Threads:  57` as it is.
  @visibleForTesting
  static Map<String, int> parseStatus(List<String> lines) {
    final out = <String, int>{};
    for (final line in lines) {
      final colon = line.indexOf(':');
      if (colon < 0) continue;
      final key = line.substring(0, colon);
      if (key != 'RssAnon' && key != 'RssFile' && key != 'VmSwap' && key != 'Threads') continue;
      final n = int.tryParse(line.substring(colon + 1).trim().split(RegExp(r'\s+')).first);
      if (n != null) out[key] = key == 'Threads' ? n : n ~/ 1024;
    }
    return out;
  }

  /// Owner of a mapping, from its name in `smaps`.
  @visibleForTesting
  static String smapsOwner(String name) {
    final n = name.toLowerCase();
    if (n.contains('dart')) return 'dart';
    if (n.contains('malloc') || n.contains('scudo') || n.contains('jemalloc')) return 'malloc';
    if (n.contains('dalvik')) return 'java';
    if (n.contains('kgsl') || n.contains('mali') || n.contains('dmabuf') || n.contains('dma_buf') || n.contains('/dev/ion')) return 'gpu';
    if (n.contains('stack')) return 'stack';
    if (n.startsWith('/')) return 'file';
    if (n.isEmpty || n.startsWith('[anon')) return 'anon';
    return 'other';
  }

  /// Rss and Swap in MiB by [smapsOwner], the mapping count, and the five
  /// largest named anonymous mappings (file paths are never named).
  @visibleForTesting
  static Map<String, Object?> summarizeSmaps(String text) {
    final rssKb = <String, int>{};
    final swapKb = <String, int>{};
    final byName = <String, int>{};
    final header = RegExp(r'^[0-9a-f]+-[0-9a-f]+ ');
    var owner = 'anon';
    var name = '';
    var maps = 0;
    for (final line in const LineSplitter().convert(text)) {
      if (header.hasMatch(line)) {
        final parts = line.split(RegExp(r'\s+'));
        name = parts.length > 5 ? parts.sublist(5).join(' ') : '';
        owner = smapsOwner(name);
        maps++;
        continue;
      }
      final isRss = line.startsWith('Rss:');
      final isSwap = line.startsWith('Swap:');
      if (!isRss && !isSwap) continue;
      final kb = int.tryParse(line.substring(line.indexOf(':') + 1).trim().split(RegExp(r'\s+')).first) ?? 0;
      if (isRss) {
        rssKb[owner] = (rssKb[owner] ?? 0) + kb;
        if (!name.startsWith('/')) byName[name.isEmpty ? '(unnamed)' : name] = (byName[name.isEmpty ? '(unnamed)' : name] ?? 0) + kb;
      } else {
        swapKb[owner] = (swapKb[owner] ?? 0) + kb;
      }
    }
    final top = byName.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return {
      'maps': maps,
      for (final e in rssKb.entries) '${e.key}_mb': e.value ~/ 1024,
      for (final e in swapKb.entries)
        if (e.value >= 1024) '${e.key}_swap_mb': e.value ~/ 1024,
      'top': [for (final e in top.take(5)) '${e.key}:${e.value ~/ 1024}'],
    };
  }

  static int? _safe(int Function() read) {
    try {
      return read();
    } catch (_) {
      return null;
    }
  }

  static int? _mb(int? bytes) => bytes == null ? null : bytes ~/ (1024 * 1024);

  /// The four lines we want from `/proc/meminfo`, in MiB; empty when the
  /// file is unreadable (tests, desktop).
  Map<String, int> _readMeminfo() {
    final file = File(meminfoPath);
    if (!file.existsSync()) return const {};
    return parseMeminfo(file.readAsLinesSync());
  }

  /// `MemAvailable:    1234567 kB` -> `{'MemAvailable': 1205}`.
  @visibleForTesting
  static Map<String, int> parseMeminfo(List<String> lines) {
    final out = <String, int>{};
    for (final line in lines) {
      final colon = line.indexOf(':');
      if (colon < 0) continue;
      final key = line.substring(0, colon);
      if (!_wanted.contains(key)) continue;
      final parts = line.substring(colon + 1).trim().split(RegExp(r'\s+'));
      final kb = int.tryParse(parts.first);
      if (kb != null) out[key] = kb ~/ 1024;
    }
    return out;
  }
}
