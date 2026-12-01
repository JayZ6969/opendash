import 'dart:io';

import 'head_unit_memory.dart';

/// The head unit's eMMC as it reports itself (sysfs, readable by any app on
/// a permissive head unit), and what has been written to it since boot.
///
/// 2026-12-01: the owner's Gen 1 (Samsung GX6BAB, 32 GB, made 01/2023)
/// reported both life estimates at 0x0B, past its rated life, with the
/// data partition taking tens of GB a day. Flash wears by what is written,
/// so this is where a rider can see it.
class StorageWear {
  const StorageWear({
    this.chip,
    this.made,
    this.lifeA,
    this.lifeB,
    this.preEol,
    this.dataWrittenBytes,
    this.uptimeSeconds,
    this.ownWrittenBytes,
  });

  final String? chip;
  final String? made;

  /// EXT_CSD DEVICE_LIFE_TIME_EST_TYP_A / _B: 1 is 0-10 % of the rated
  /// life used, ... 10 is 90-100 %, 11 is past it; 0 not given.
  final int? lifeA;
  final int? lifeB;

  /// EXT_CSD PRE_EOL_INFO, the spare blocks: 1 normal, 2 warning (80 %
  /// used), 3 urgent.
  final int? preEol;

  /// Sectors the data partition was sent since boot, as bytes. On kernels
  /// before 4.18 this counts discards too, and `/data` is mounted with
  /// `discard`: an upper bound, not what reached the cells.
  final int? dataWrittenBytes;
  final double? uptimeSeconds;

  /// What OpenDash itself has written since it started (`/proc/self/io`).
  final int? ownWrittenBytes;

  static const _host = '/sys/class/mmc_host/mmc0';

  /// The worst of the two estimates.
  int? get life => [lifeA, lifeB].whereType<int>().where((v) => v > 0).fold<int?>(null, (a, b) => a == null || b > a ? b : a);

  bool get pastRatedLife => (life ?? 0) >= 11;
  bool get spareLow => (preEol ?? 0) >= 2;

  /// Data written a day at the rate since boot.
  double? get dataGbPerDay {
    final w = dataWrittenBytes, up = uptimeSeconds;
    if (w == null || up == null || up < 600) return null;
    return w / up * 86400 / 1e9;
  }

  static String lifeText(int? v) => switch (v) {
        null || 0 => 'Not given',
        >= 1 && <= 10 => '${(v - 1) * 10}–${v * 10} % used',
        11 => 'Past its rated life',
        _ => 'Unknown ($v)',
      };

  static String preEolText(int? v) => switch (v) {
        null || 0 => 'Not given',
        1 => 'Normal',
        2 => 'Warning: 80 % used',
        3 => 'Urgent',
        _ => 'Unknown ($v)',
      };

  Map<String, Object?> toLog() => {
        'chip': chip,
        'made': made,
        'life_a': lifeA,
        'life_b': lifeB,
        'pre_eol': preEol,
        'data_written_mb': dataWrittenBytes == null ? null : dataWrittenBytes! ~/ 1000000,
        'uptime_h': uptimeSeconds == null ? null : (uptimeSeconds! / 3600).toStringAsFixed(1),
        'own_written_mb': ownWrittenBytes == null ? null : ownWrittenBytes! ~/ 1000000,
      };

  /// Reads everything it can; a file that cannot be read leaves its field
  /// null. [root] is a fake sysfs tree in tests.
  static Future<StorageWear> read({String root = ''}) async {
    Future<String?> text(String path) async {
      try {
        return (await File('$root$path').readAsString()).trim();
      } catch (_) {
        return null;
      }
    }

    int? hex(String? s) => s == null ? null : int.tryParse(s.replaceFirst('0x', ''), radix: 16);

    String? card;
    try {
      card = await Directory('$root$_host')
          .list()
          .map((e) => e.path)
          .firstWhere((p) => p.split('/').last.startsWith('mmc0:'), orElse: () => '');
    } catch (_) {}
    final dev = card == null || card.isEmpty ? null : card.substring(root.length);

    final life = dev == null ? null : (await text('$dev/life_time'))?.split(RegExp(r'\s+'));
    return StorageWear(
      chip: dev == null ? null : await text('$dev/name'),
      made: dev == null ? null : await text('$dev/date'),
      lifeA: life == null || life.isEmpty ? null : hex(life[0]),
      lifeB: life == null || life.length < 2 ? null : hex(life[1]),
      preEol: dev == null ? null : hex(await text('$dev/pre_eol_info')),
      dataWrittenBytes: await _dataWritten(root),
      uptimeSeconds: double.tryParse((await text('/proc/uptime'))?.split(' ').first ?? ''),
      ownWrittenBytes: ioWriteBytes(await text('/proc/self/io')),
    );
  }

  /// The `userdata` partition's written sectors, found by its name.
  static Future<int?> _dataWritten(String root) async {
    try {
      await for (final e in Directory('$root/sys/block/mmcblk0').list()) {
        final name = e.path.split('/').last;
        if (!name.startsWith('mmcblk0p')) continue;
        final uevent = await File('${e.path}/uevent').readAsString();
        if (!uevent.contains('PARTNAME=userdata')) continue;
        final f = (await File('${e.path}/stat').readAsString()).trim().split(RegExp(r'\s+'));
        final sectors = f.length > 6 ? int.tryParse(f[6]) : null;
        return sectors == null ? null : sectors * 512;
      }
    } catch (_) {}
    return null;
  }

  static int? ioWriteBytes(String? io) {
    if (io == null) return null;
    for (final line in io.split('\n')) {
      if (line.startsWith('write_bytes:')) return int.tryParse(line.split(':').last.trim());
    }
    return null;
  }
}

/// One process's writes over a window, from two root reads of
/// `/proc/<pid>/io` through the diagnostics service.
class ProcessWrites {
  const ProcessWrites(this.name, this.bytesPerHour);
  final String name;
  final int bytesPerHour;
  int get mbPerHour => bytesPerHour ~/ 1000000;
}

/// The command and the parsing for "who is writing": `ps` for the names,
/// then every process's written bytes.
abstract final class HeadUnitWrites {
  static const command = r'sh -c ps${IFS}-A${IFS}-o${IFS}PID,NAME;grep${IFS}-H${IFS}^write_bytes${IFS}/proc/[0-9]*/io';

  static final _ps = RegExp(r'^\s*(\d+)\s+(\S.*)$');
  static final _io = RegExp(r'^/proc/(\d+)/io:write_bytes:\s*(\d+)');

  /// pid → (name, written bytes).
  static Map<int, (String, int)> parse(String text) {
    final names = <int, String>{};
    final written = <int, int>{};
    for (final line in text.split('\n')) {
      final io = _io.firstMatch(line);
      if (io != null) {
        written[int.parse(io.group(1)!)] = int.parse(io.group(2)!);
        continue;
      }
      final ps = _ps.firstMatch(line);
      if (ps != null) names[int.parse(ps.group(1)!)] = ps.group(2)!.trim();
    }
    return {
      for (final e in written.entries) e.key: (names[e.key] ?? '?', e.value),
    };
  }

  /// What each process wrote between two reads [seconds] apart, as an
  /// hourly rate, largest first. A process that started between the reads
  /// counts from zero; one that ended is gone.
  static List<ProcessWrites> rates(Map<int, (String, int)> a, Map<int, (String, int)> b, double seconds) {
    if (seconds <= 0) return const [];
    final byName = <String, int>{};
    for (final e in b.entries) {
      final before = a[e.key];
      final delta = e.value.$2 - (before != null && before.$1 == e.value.$1 ? before.$2 : 0);
      if (delta <= 0) continue;
      byName[e.value.$1] = (byName[e.value.$1] ?? 0) + delta;
    }
    return [
      for (final e in byName.entries) ProcessWrites(e.key, (e.value / seconds * 3600).round()),
    ]..sort((x, y) => y.bytesPerHour.compareTo(x.bytesPerHour));
  }

  static String loggable(String name) => HeadUnitMemory.loggable(name);
}
