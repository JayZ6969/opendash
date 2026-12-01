import 'dart:collection';

/// One `app.memory` sample, kept for the Diagnostics → Memory chart.
class MemorySample {
  const MemorySample({required this.atMicros, required this.rssMb, this.availableMb, this.swapFreeMb});
  final int atMicros;
  final int rssMb;
  final int? availableMb;
  final int? swapFreeMb;
}

/// What the memory sampler has seen in this process, for Diagnostics →
/// Memory: the last [keep] samples (two hours at 15 s), the latest
/// figures and the latest `/proc/self/smaps` split by owner. Filled by
/// `AnalyticsHealthSampler` whether or not logging is on.
class MemoryStats {
  MemoryStats._();
  static final instance = MemoryStats._();

  static const keep = 480;

  final _samples = ListQueue<MemorySample>();
  Map<String, Object?> latest = const {};
  Map<String, Object?> map = const {};
  int? mapAtMicros;
  int peakRssMb = 0;
  int? lowestAvailableMb;

  /// The memory the previous process had when it restarted itself, if it
  /// did (`MemoryGuard`).
  int? lastRestartMb;

  List<MemorySample> get samples => List.unmodifiable(_samples);

  void add(int atMicros, Map<String, Object?> data) {
    latest = data;
    final rss = data['rss_mb'];
    if (rss is! int) return;
    final available = data['system_mem_available_mb'];
    if (rss > peakRssMb) peakRssMb = rss;
    if (available is int && (lowestAvailableMb == null || available < lowestAvailableMb!)) lowestAvailableMb = available;
    _samples.addLast(MemorySample(
      atMicros: atMicros,
      rssMb: rss,
      availableMb: available is int ? available : null,
      swapFreeMb: data['swap_free_mb'] as int?,
    ));
    while (_samples.length > keep) {
      _samples.removeFirst();
    }
  }

  void setMap(int atMicros, Map<String, Object?> summary) {
    map = summary;
    mapAtMicros = atMicros;
  }

  void resetForTest() {
    _samples.clear();
    latest = const {};
    map = const {};
    mapAtMicros = null;
    peakRssMb = 0;
    lowestAvailableMb = null;
    lastRestartMb = null;
  }
}
