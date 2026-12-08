import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/pack_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  late PackStore store;
  final pack = Uint8List.fromList('{"format":1}'.codeUnits);
  final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsService.resetForTest();
    await PrefsService.init();
    root = Directory.systemTemp.createTempSync('packs');
    store = PackStore(root);
  });
  tearDown(() => root.deleteSync(recursive: true));

  String? put(String id, {int version = 1, Uint8List? bytes, Map<String, Uint8List>? pngs}) => store.write(id, bytes ?? pack,
      pngs ?? {'sky': png}, const {'classic.speed': 0.2}, name: 'Dusk', version: version, origin: 'Yours', build: 7);

  test('written once and read back, with its scrims and where its pictures are', () {
    expect(put('pack:local/dusk'), isNull);
    final p = store.index().single;
    expect((p.storedId, p.name, p.version, p.origin, p.checkedBuild, p.setAside), ('pack:local/dusk', 'Dusk', 1, 'Yours', 7, false));
    final back = store.read(p)!;
    expect(back.pack, pack);
    expect(File(back.pngPaths['sky']!).readAsBytesSync(), png);
    expect(back.scrims, {'classic.speed': 0.2});
  });

  test('a thirteenth pack is refused', () {
    for (var i = 0; i < 12; i++) {
      expect(put('pack:local/pk$i', bytes: Uint8List.fromList('{"n":$i}'.codeUnits)), isNull);
    }
    expect(put('pack:local/pk12', bytes: Uint8List.fromList('{"n":12}'.codeUnits)), contains('12'));
    expect(store.index(), hasLength(12));
  });

  test('more than 40 MB in all is refused', () {
    final big = Uint8List(15 * 1024 * 1024);
    expect(put('pack:local/aaa', pngs: {'x': big}), isNull);
    expect(put('pack:local/bbb', bytes: Uint8List.fromList('{"b":1}'.codeUnits), pngs: {'x': big}), isNull);
    expect(put('pack:local/ccc', bytes: Uint8List.fromList('{"c":1}'.codeUnits), pngs: {'x': big}), contains('40 MB'));
  });

  test('a file changed on disk is not read', () {
    put('pack:local/dusk');
    final p = store.index().single;
    final dir = Directory('${root.path}/packs/${p.sha256}');
    File('${dir.path}/pack.odtheme').writeAsStringSync('{"format":1,"x":1}');
    expect(store.read(p), isNull);
    put('pack:local/dusk', version: 2, bytes: Uint8List.fromList('{"v":2}'.codeUnits));
    final q = store.index().single;
    File(store.read(q)!.pngPaths['sky']!).writeAsBytesSync([0, 0, 0]);
    expect(store.read(q), isNull);
  });

  test('a newer version replaces the old one and its folder', () {
    put('pack:local/dusk');
    final old = store.index().single.sha256;
    put('pack:local/dusk', version: 2, bytes: Uint8List.fromList('{"v":2}'.codeUnits));
    expect(store.index().single.version, 2);
    expect(Directory('${root.path}/packs/$old').existsSync(), isFalse);
  });

  test('removed: the folder and the entry go', () {
    put('pack:local/dusk');
    final sha = store.index().single.sha256;
    store.remove('pack:local/dusk');
    expect(store.index(), isEmpty);
    expect(Directory('${root.path}/packs/$sha').existsSync(), isFalse);
  });

  test('set aside, and back', () {
    put('pack:local/dusk');
    store.setAside('pack:local/dusk', true);
    expect(store.index().single.setAside, isTrue);
    store.setAside('pack:local/dusk', false);
    expect(store.index().single.setAside, isFalse);
  });

  test('what a crash left half written is cleared, and folders nobody lists go', () {
    put('pack:local/dusk');
    Directory('${root.path}/packs/.tmp-abc').createSync(recursive: true);
    Directory('${root.path}/packs/0000').createSync(recursive: true);
    PackStore(root).tidy();
    expect(Directory('${root.path}/packs/.tmp-abc').existsSync(), isFalse);
    expect(Directory('${root.path}/packs/0000').existsSync(), isFalse);
    expect(store.read(store.index().single), isNotNull);
  });

  test('a broken index reads as none', () async {
    await PrefsService.setString(PackStore.indexKey, '{not json');
    expect(store.index(), isEmpty);
    await PrefsService.setString(PackStore.indexKey, '[{"storedId":3}]');
    expect(store.index(), isEmpty);
  });
}
