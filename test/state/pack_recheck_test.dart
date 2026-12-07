import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/services/picture_codec.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/pack_inbox.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/state/pack_store.dart';
import 'package:opendash/state/theme_choice.dart';
import 'package:opendash/state/theme_states.dart';
import 'package:opendash/theme_pack/pack_format.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../conformance/support.dart';

/// Reads the colour back out of the PNG it was "encoded" into.
class _StoredCodec extends PictureCodec {
  const _StoredCodec();
  @override
  Future<CodedPicture?> recode(Uint8List bytes, {Size size = const Size(1280, 768), String fit = 'cover'}) async {
    final rgb = bytes.length >= 7 ? bytes.sublist(4, 7) : const [8, 10, 14];
    return CodedPicture(PackPicture(16, 10, Uint8List.fromList([for (var i = 0; i < 160; i++) ...[...rgb, 255]])), bytes);
  }
}

final _png = base64.encode([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]);

Uint8List packBytes() {
  final j = jsonDecode(File('test/theme_pack/fixtures/minimal.odtheme').readAsStringSync()) as Map<String, dynamic>;
  j['assets'] = {'sky': {'type': 'image/png', 'data': _png}};
  j['background'] = {'image': 'sky'};
  return Uint8List.fromList(utf8.encode(jsonEncode(j)));
}

void main() {
  late Directory files;
  late ProviderContainer c;
  const id = 'pack:local/dusk';

  setUpAll(loadDashFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsService.resetForTest();
    await PrefsService.init();
    files = Directory.systemTemp.createTempSync('recheck');
    BuildInfo.number = 2;
  });
  tearDown(() {
    c.dispose();
    PackRegistry.clear();
    BuildInfo.number = null;
    files.deleteSync(recursive: true);
  });

  ProviderContainer boot(List<int> storedRgb) {
    final store = PackStore(files);
    store.write(id, packBytes(), {'sky': Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, ...storedRgb])}, const {},
        name: 'Dusk', version: 1, origin: 'Yours', build: 1);
    PackRegistry.atBoot(store: store);
    ThemeChoice.load().switchTo(id).save();
    c = ProviderContainer(overrides: [
      packStoreProvider.overrideWithValue(store),
      pictureCodecProvider.overrideWithValue(const _StoredCodec()),
    ]);
    c.read(vehicleProvider.notifier).setLocked(false);
    return c;
  }

  test('a pack that still passes is marked as checked on this build', () async {
    boot(const [8, 10, 14]);
    await c.read(packInboxProvider.notifier).recheck();
    expect(PackStore(files).index().single.checkedBuild, 2);
    expect(themeById(id).id, id);
  });

  test('one this build refuses is set aside: Classic, and the rider told once', () async {
    boot(const [255, 255, 255]);
    expect(c.read(storedThemeIdProvider), id);
    await c.read(packInboxProvider.notifier).recheck();
    await pumpEventQueue();
    expect(PackStore(files).index().single.setAside, isTrue);
    expect(themeById(id).id, 'classic');
    expect(c.read(storedThemeIdProvider), 'classic');
    expect(c.read(themeWithdrawalProvider)?.name, 'Dusk');
  });

  test('nothing is checked again on the build it was checked on', () async {
    BuildInfo.number = 1;
    boot(const [255, 255, 255]);
    await c.read(packInboxProvider.notifier).recheck();
    expect(PackStore(files).index().single.setAside, isFalse);
  });
}
