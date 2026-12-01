import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/storage_wear.dart';

/// Diagnostics → Storage: the eMMC's own wear and who writes to it.
void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('sysfs'));
  tearDown(() => root.deleteSync(recursive: true));

  void put(String path, String text) => File('${root.path}$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  test('reads the owner\'s head unit as it was on 2026-12-01', () async {
    const card = '/sys/class/mmc_host/mmc0/mmc0:0001';
    put('$card/name', 'GX6BAB\n');
    put('$card/date', '01/2023\n');
    put('$card/life_time', '0x0b 0x0b\n');
    put('$card/pre_eol_info', '01\n');
    put('/sys/block/mmcblk0/mmcblk0p13/uevent', 'PARTNAME=modemst1\n');
    put('/sys/block/mmcblk0/mmcblk0p13/stat', '1 0 1 0 5 0 1038336 0 0 0 0\n');
    put('/sys/block/mmcblk0/mmcblk0p60/uevent', 'MAJOR=179\nPARTNAME=userdata\n');
    put('/sys/block/mmcblk0/mmcblk0p60/stat', ' 422636 0 14261218 3465610 8734599 4 289317453 12220230 0 10942950 15666070\n');
    put('/proc/uptime', '166254.99 960022.90\n');
    put('/proc/self/io', 'rchar: 1\nwchar: 2\nwrite_bytes: 99229696\ncancelled_write_bytes: 0\n');

    final w = await StorageWear.read(root: root.path);
    expect(w.chip, 'GX6BAB');
    expect(w.made, '01/2023');
    expect((w.lifeA, w.lifeB, w.life), (11, 11, 11));
    expect(w.pastRatedLife, isTrue);
    expect(StorageWear.lifeText(w.life), 'Past its rated life');
    expect(w.preEol, 1);
    expect(w.spareLow, isFalse);
    expect(w.dataWrittenBytes, 289317453 * 512);
    expect(w.dataGbPerDay, closeTo(77, 1));
    expect(w.ownWrittenBytes, 99229696);
  });

  test('what cannot be read stays empty, and nothing throws', () async {
    final w = await StorageWear.read(root: root.path);
    expect(w.chip, isNull);
    expect(w.life, isNull);
    expect(w.dataGbPerDay, isNull);
    expect(StorageWear.lifeText(w.life), 'Not given');
  });

  test('life estimates read as stated ranges', () {
    expect(StorageWear.lifeText(1), '0–10 % used');
    expect(StorageWear.lifeText(10), '90–100 % used');
    expect(StorageWear.preEolText(2), 'Warning: 80 % used');
  });

  test('writers: the change between two reads, by name, as an hourly rate', () {
    const a = '''
  PID NAME
  895 zygote64
18750 in.abhijithvijayan.opendash
  607 /vendor/bin/rmt_storage
/proc/895/io:write_bytes: 1000000
/proc/18750/io:write_bytes: 5000000
/proc/607/io:write_bytes: 7000000
''';
    const b = '''
  PID NAME
  895 zygote64
18750 in.abhijithvijayan.opendash
  700 com.olaelectric.dataaggregator
/proc/895/io:write_bytes: 4000000
/proc/18750/io:write_bytes: 5500000
/proc/700/io:write_bytes: 2000000
''';
    final rates = HeadUnitWrites.rates(HeadUnitWrites.parse(a), HeadUnitWrites.parse(b), 36);
    expect([for (final r in rates) (r.name, r.bytesPerHour)], [
      ('zygote64', 300000000),
      ('com.olaelectric.dataaggregator', 200000000),
      ('in.abhijithvijayan.opendash', 50000000),
    ], reason: 'a process that started counts from zero; one that ended is gone');
  });

  test('a pid reused by another process counts from zero', () {
    final a = HeadUnitWrites.parse('  10 old\n/proc/10/io:write_bytes: 900\n');
    final b = HeadUnitWrites.parse('  10 new\n/proc/10/io:write_bytes: 100\n');
    expect(HeadUnitWrites.rates(a, b, 3600).single.bytesPerHour, 100);
  });
}
