/// One process in `dumpsys meminfo`'s "Total PSS by process".
class ProcessMemory {
  const ProcessMemory(this.name, this.kb);
  final String name;
  final int kb;
  int get mb => kb ~/ 1024;
}

/// The head unit's memory as `dumpsys meminfo` gives it: every process by
/// proportional set size (shared pages split between their users), and
/// the totals. "Lost" is what the kernel holds that no process accounts
/// for: graphics and driver memory among it.
class HeadUnitMemory {
  const HeadUnitMemory({required this.processes, this.totalKb, this.freeKb, this.usedKb, this.lostKb});
  final List<ProcessMemory> processes;
  final int? totalKb;
  final int? freeKb;
  final int? usedKb;
  final int? lostKb;

  static final _process = RegExp(r'^\s*([\d,]+)K: (.+?) \(pid \d+');
  static final _total = RegExp(r'^\s*(Total|Free|Used|Lost) RAM:\s+(-?[\d,]+)K');

  /// Android 10 says "Total PSS by process"; Android 13 lists RSS first,
  /// then PSS: the PSS list is used when there is one.
  static HeadUnitMemory parse(String text) {
    final lists = <String, List<ProcessMemory>>{};
    String? section;
    final totals = <String, int>{};
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('Total ') && trimmed.endsWith('by process:')) {
        section = trimmed.contains('PSS') ? 'pss' : trimmed.contains('RSS') ? 'rss' : null;
        continue;
      }
      if (trimmed.endsWith(':') && !trimmed.contains('K:')) section = null;
      final t = _total.firstMatch(line);
      if (t != null) {
        totals[t.group(1)!] = int.parse(t.group(2)!.replaceAll(',', ''));
        continue;
      }
      if (section == null) continue;
      final m = _process.firstMatch(line);
      if (m != null) {
        (lists[section] ??= []).add(ProcessMemory(m.group(2)!, int.parse(m.group(1)!.replaceAll(',', ''))));
      }
    }
    final processes = lists['pss'] ?? lists['rss'] ?? const <ProcessMemory>[];
    return HeadUnitMemory(
      processes: [...processes]..sort((a, b) => b.kb.compareTo(a.kb)),
      totalKb: totals['Total'],
      freeKb: totals['Free'],
      usedKb: totals['Used'],
      lostKb: totals['Lost'],
    );
  }

  /// A process name that may go in the log: the system's and the
  /// scooter's own; any other app is only "app" (what a rider installed
  /// is theirs).
  static String loggable(String name) {
    const prefixes = ['in.abhijithvijayan.', 'com.android.', 'android.', 'com.olaelectric.', 'com.ola.', 'com.qualcomm.', 'com.qti.', 'vendor.', 'system', 'surfaceflinger', 'zygote', '/'];
    return prefixes.any(name.startsWith) ? name : 'app';
  }
}
