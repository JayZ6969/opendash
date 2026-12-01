import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/head_unit_memory.dart';

const _android10 = '''
Applications Memory Usage (in Kilobytes):
Uptime: 119197000 Realtime: 119197000

Total PSS by process:
    973,120K: in.abhijithvijayan.opendash (pid 4321 / activities)
    182,400K: system (pid 1100)
    120,064K: com.android.hmiserverapp (pid 2200)
     95,000K: com.whatsapp (pid 3300)
      1,024K: zygote (pid 600)

Total PSS by OOM adjustment:
    973,120K: Foreground
        973,120K: in.abhijithvijayan.opendash (pid 4321 / activities)

Total RAM: 2,913,184K (status critical)
 Free RAM:   133,120K (   20,000K cached pss +   100,000K cached kernel +    13,120K free)
 Used RAM: 2,400,000K (2,100,000K used pss +   300,000K kernel)
 Lost RAM:   650,240K
''';

void main() {
  test('reads the processes by PSS, largest first, and the totals', () {
    final m = HeadUnitMemory.parse(_android10);
    expect(m.processes.map((p) => p.name), [
      'in.abhijithvijayan.opendash',
      'system',
      'com.android.hmiserverapp',
      'com.whatsapp',
      'zygote',
    ], reason: 'the OOM-adjustment list repeats processes and is not read');
    expect(m.processes.first.mb, 950);
    expect(m.totalKb, 2913184);
    expect(m.freeKb, 133120);
    expect(m.usedKb, 2400000);
    expect(m.lostKb, 650240);
  });

  test('Android 13 lists RSS first: the PSS list is the one used', () {
    final m = HeadUnitMemory.parse('''
Total RSS by process:
    400,000K: system (pid 1)
Total PSS by process:
    300,000K: system (pid 1)
Total PSS by OOM adjustment:
''');
    expect(m.processes.single.kb, 300000);
  });

  test('an app the rider installed is never named in the log', () {
    expect(HeadUnitMemory.loggable('com.whatsapp'), 'app');
    expect(HeadUnitMemory.loggable('com.android.hmiserverapp'), 'com.android.hmiserverapp');
    expect(HeadUnitMemory.loggable('in.abhijithvijayan.opendash'), 'in.abhijithvijayan.opendash');
    expect(HeadUnitMemory.loggable('system'), 'system');
  });

  test('nothing readable is an empty list', () {
    expect(HeadUnitMemory.parse('Permission Denial').processes, isEmpty);
  });
}
