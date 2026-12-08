// The gallery's newer version of a built-in theme (PackCore.galleryIds)
// replaces the bundled copy under the same id, after a trial and Keep.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart' show Directionality, MediaQuery, Size, MediaQueryData, SingleChildScrollView, TextDirection, ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/screens/settings/sections/more_themes.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/services/trusted_clock.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/bundled_packs.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/gallery_state.dart';
import 'package:opendash/state/pack_inbox.dart';
import 'package:opendash/state/pack_registry.dart';
import 'package:opendash/state/pack_store.dart';
import 'package:opendash/state/riding_lockout.dart';
import 'package:opendash/state/theme_choice.dart';
import 'package:opendash/state/theme_states.dart';
import 'package:opendash/state/theme_trial.dart';
import 'package:opendash/state/toast_state.dart';
import 'package:opendash/state/usage_ping.dart';
import 'package:opendash/theme_pack/gallery_index.dart';
import 'package:opendash/theme_pack/pack_format.dart';
import 'package:opendash/themes/pack/pack_theme.dart';
import 'package:opendash/themes/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../conformance/support.dart';

class _Files extends MockPlatformService {
  _Files(this.dir);
  final Directory dir;
  @override
  String? externalFilesDir() => dir.path;

  @override
  String? internalFilesDir() => dir.path;
}

class _Held extends RidingLockout {
  @override
  bool build() => false;
}

const url = 'https://gallery.example/themes/v1/index.json';

/// The bundled Apex at [version], renamed so the copy can be told apart.
Uint8List apex({int version = 2, String id = 'apex', int? minOpenDash}) {
  final j = jsonDecode(File('assets/packs/apex.odtheme').readAsStringSync()) as Map<String, dynamic>;
  j['version'] = version;
  j['id'] = id;
  j['name'] = 'Apex $version';
  if (minOpenDash != null) j['minOpenDash'] = minOpenDash;
  return Uint8List.fromList(utf8.encode(jsonEncode(j)));
}

void main() {
  late SimpleKeyPair pair;
  late String key;
  late Directory files, inbox;
  late _Files p;
  late ProviderContainer c;
  var up = false;

  setUpAll(() async {
    await loadDashFonts();
    pair = await Ed25519().newKeyPair();
    key = base64.encode((await pair.extractPublicKey()).bytes);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsService.resetForTest();
    await PrefsService.init();
    PackRegistry.clear();
    TrustedClock.resetForTest();
    files = Directory.systemTemp.createTempSync('files');
    inbox = Directory.systemTemp.createTempSync('inbox');
    p = _Files(files);
  });
  tearDown(() {
    if (up) c.dispose();
    up = false;
    PackRegistry.clear();
    files.deleteSync(recursive: true);
    inbox.deleteSync(recursive: true);
    TrustedClock.wall = DateTime.now;
  });

  PackStore store() => PackStore(Directory('${files.path}/themes'));

  Future<String> sign(List<int> bytes) async => base64.encode((await Ed25519().sign(bytes, keyPair: pair)).bytes);

  Map<String, Object?> entryFor(Uint8List bytes, String id, int version, {int minOpenDash = 0}) => {
        'id': id,
        'version': version,
        'name': 'Apex',
        'blurb': 'Apex, newer',
        'author': 'OpenDash',
        'appearance': 'both',
        'sha256': sha256Hex(bytes),
        'bytes': bytes.length,
        'url': 'packs/$id-$version.odtheme',
        'minOpenDash': minOpenDash,
      };

  Future<Uint8List> serve(String at, {required int issued, required Map<String, Uint8List> packs, int minOpenDash = 0}) async {
    final index = Uint8List.fromList(utf8.encode(jsonEncode({
      'format': 1,
      'name': 'OpenDash gallery',
      'issued': issued,
      'packs': [
        for (final MapEntry(:key, :value) in packs.entries)
          entryFor(value, key.split('@').first, int.parse(key.split('@').last), minOpenDash: minOpenDash),
      ],
    })));
    p.fetchAnswers[at] = (status: 200, etag: null, body: utf8.decode(index));
    p.fetchAnswers['$at.sig'] = (status: 200, etag: null, body: await sign(index));
    for (final MapEntry(:key, :value) in packs.entries) {
      final id = key.split('@').first, v = key.split('@').last;
      p.byteAnswers[galleryResolve(at, 'packs/$id-$v.odtheme')] = (status: 200, body: value);
    }
    return index;
  }

  Future<ProviderContainer> boot({List<CatalogWithdrawnPack>? withdrawn}) async {
    c = ProviderContainer(overrides: [
      platformServiceProvider.overrideWithValue(p),
      galleryConfigProvider.overrideWithValue((url: url, key: key)),
      builtInUpdateSourcesProvider.overrideWithValue(const []),
      packInboxDirProvider.overrideWithValue(inbox),
      ridingLockoutProvider.overrideWith(_Held.new),
      galleryReachableProvider.overrideWithValue(true),
      if (withdrawn != null) catalogWithdrawnPacksProvider.overrideWithValue(withdrawn),
    ]);
    up = true;
    c.read(vehicleProvider.notifier).setLocked(false);
    c.read(galleryProvider);
    c.read(themeWithdrawalProvider);
    await c.read(galleryProvider.notifier).started;
    return c;
  }

  /// A restart: the registry built again from the store, a new container.
  Future<void> restart({List<CatalogWithdrawnPack>? withdrawn}) async {
    c.dispose();
    up = false;
    PackRegistry.atBoot(store: store());
    await boot(withdrawn: withdrawn);
  }

  /// Gets Apex [version] from the gallery and keeps it.
  Future<void> keepFromGallery(int version, {int issued = 1}) async {
    await serve(url, issued: issued, packs: {'apex@$version': apex(version: version)});
    final g = c.read(galleryProvider.notifier);
    await g.refresh();
    await g.get(g.offered.single);
    expect(c.read(themeTrialProvider)?.to, PackRegistry.nextId('apex'));
    c.read(themeTrialProvider.notifier).keep();
  }

  GalleryEntry entryOf(String id) => c.read(galleryProvider).index!.packs.firstWhere((e) => e.id == id);

  bool drawnByCopy(int version) {
    final t = themeById('apex');
    return t is PackTheme && !t.bundled && t.layout?.version == version && isSuperseded('apex');
  }

  test('the bundled copies carry a version, and a plain id is a stored id only for the gallery\'s copy of a built-in theme', () {
    for (final id in BundledPacks.ids) {
      expect(BundledPacks.versionOf(id), greaterThanOrEqualTo(1), reason: id);
    }
    expect(PackStore.installedId('apex'), isFalse);
    expect(PackStore.installedId('apex', gallery: true), isTrue);
    expect(PackStore.installedId('classic', gallery: true), isFalse);
    expect(PackStore.installedId('dusk', gallery: true), isFalse);
    final s = store();
    expect(s.write('apex', apex(), const {}, const {}, name: 'Apex', version: 2, origin: 'Yours', build: 1), isNotNull,
        reason: 'only a pack the gallery proved may take a plain id');
    expect(s.stage('apex', apex(), const {}, const {}, name: 'Apex', version: 2, origin: 'Gallery', build: 1, gallery: true), isNull,
        reason: 'staged over the bundled copy, with no stored copy');
    expect(s.index(), isEmpty);
    expect(s.staged()?.storedId, 'apex');
    s.discard();
    expect(s.staged(), isNull);
  });

  test('a built-in theme is offered only when the gallery has a higher version than the bundled one, as an Update', () async {
    await serve(url, issued: 1, packs: {'apex@1': apex(version: 1), 'pulse@1': apex(version: 1, id: 'pulse')});
    await boot();
    final g = c.read(galleryProvider.notifier);
    expect(g.offered, isEmpty);
    await serve(url, issued: 2, packs: {'apex@2': apex()});
    await g.refresh();
    expect(g.offered.single.id, 'apex');
    expect(g.builtInVersion(g.offered.single), 1);
  });

  test('Get tries it beside the bundled copy; Go back changes nothing', () async {
    ThemeChoice.load().switchTo('apex').save();
    await serve(url, issued: 1, packs: {'apex@2': apex()});
    await boot();
    final bundled = themeById('apex');
    final g = c.read(galleryProvider.notifier);
    await g.get(g.offered.single);
    expect(c.read(themeTrialProvider)?.to, 'apex@next');
    expect(c.read(chosenSkinProvider).name, 'Apex 2');
    expect(store().index(), isEmpty, reason: 'nothing stored before Keep');
    c.read(themeTrialProvider.notifier).goBack();
    expect(store().staged(), isNull);
    expect(store().index(), isEmpty);
    expect(identical(themeById('apex'), bundled), isTrue);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(c.read(installedThemesProvider), isEmpty);
  });

  test('Keep makes it the theme under the same id, and it stays so after a restart', () async {
    ThemeChoice.load().switchTo('apex').save();
    await boot();
    await keepFromGallery(2);
    final e = store().index().single;
    expect(e.storedId, 'apex');
    expect(e.gallery, isTrue);
    expect(e.version, 2);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(drawnByCopy(2), isTrue);
    expect(c.read(chosenSkinProvider).name, 'Apex 2');
    expect(c.read(installedThemesProvider), isEmpty, reason: 'never a second Apex under Installed');
    expect([for (final t in c.read(selectableThemesProvider)) t.id].where((id) => id == 'apex'), hasLength(1));
    expect(pingTheme('apex', installed: store().index()), 'apex');
    expect(logThemeId('apex'), 'apex');
    expect(c.read(galleryProvider.notifier).offered, isEmpty, reason: 'version 2 is the one in use');

    await restart();
    expect(drawnByCopy(2), isTrue);
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(c.read(chosenSkinProvider).name, 'Apex 2');
  });

  test('a newer version again is an Update over the kept copy', () async {
    await boot();
    await keepFromGallery(2);
    await serve(url, issued: 2, packs: {'apex@3': apex(version: 3)});
    final g = c.read(galleryProvider.notifier);
    await g.refresh();
    expect(g.builtInVersion(g.offered.single), 2);
    expect(galleryUpdateFor(c.read(galleryProvider).index, store().index().single)?.version, 3);
    await g.get(g.offered.single);
    expect(store().index().single.version, 2, reason: 'nothing replaced before Keep');
    c.read(themeTrialProvider.notifier).keep();
    expect(store().index().single.version, 3);
    expect(drawnByCopy(3), isTrue);
  });

  test('the same or a lower version is refused', () async {
    await boot();
    final inbox = c.read(packInboxProvider.notifier);
    expect(await inbox.installBytes(apex(version: 1), space: galleryPackSpace, sourceName: 'Gallery', gallery: true), isNull);
    expect(c.read(toastProvider)!.message, contains('already has this version'));
    await keepFromGallery(2);
    expect(await inbox.installBytes(apex(version: 2), space: galleryPackSpace, sourceName: 'Gallery', gallery: true), isNull);
    expect(await inbox.installBytes(apex(version: 1), space: galleryPackSpace, sourceName: 'Gallery', gallery: true), isNull);
    expect(c.read(toastProvider)!.message, contains('already has version 2'));
    expect(store().staged(), isNull);
    expect(store().index().single.version, 2);
  });

  test('Classic cannot be superseded', () async {
    final classic = apex(id: 'classic');
    expect(parsePack(classic, fromGallery: true).pack, isNull);
    await serve(url, issued: 1, packs: {'classic@9': classic});
    await boot();
    expect(c.read(galleryProvider.notifier).offered, isEmpty);
    expect(await c.read(packInboxProvider.notifier).installBytes(classic, space: galleryPackSpace, sourceName: 'Gallery', gallery: true), isNull);
    final asClassic = PackRegistry.fromPack('classic', parsePack(apex(version: 9), bundled: true).pack!, const {}, const {})!;
    expect(asClassic.id, 'classic');
    expect(supersede(asClassic), isFalse);
    expect(PackRegistry.isBuiltInCopy('classic'), isFalse);
    expect(PackStore.installedId('classic', gallery: true), isFalse);
    expect(c.read(galleryProvider.notifier).builtInVersion(entryOf('classic')), isNull);
    expect(identical(classicTheme, codeClassic), isTrue);
  });

  test('a broken stored copy falls back to the bundled one at the next start, and the rider is told once', () async {
    // A build above every minOpenDash in the bundled catalogue.
    BuildInfo.number = 999999;
    addTearDown(() => BuildInfo.number = null);
    ThemeChoice.load().switchTo('apex').save();
    await boot();
    await keepFromGallery(2);
    final e = store().index().single;
    // The same size, other bytes: only the full recheck catches it.
    final f = File('${store().folderOf(e).path}/pack.odtheme');
    final bytes = f.readAsBytesSync();
    f.writeAsBytesSync([...bytes.sublist(0, bytes.length - 2), 0x20, 0x7D]);
    await restart();
    await c.read(packInboxProvider.notifier).recheck();
    await pumpEventQueue();
    expect(isSuperseded('apex'), isFalse);
    expect(themeById('apex').name, 'Apex');
    expect(c.read(chosenSkinProvider).name, 'Apex');
    expect(c.read(storedThemeIdProvider), 'apex', reason: 'the rider stays on Apex, never moved to Classic');
    expect(store().index().single.setAside, isTrue);
    expect(c.read(themeWithdrawalProvider)?.theme, 'apex');
    expect(c.read(themeWithdrawalProvider)?.message, contains('back on the built-in'));

    // Files the size changed: left out at the start already.
    File('${store().folderOf(e).path}/pack.odtheme').writeAsStringSync('{}');
    store().setAside('apex', false);
    PackRegistry.atBoot(store: store());
    expect(isSuperseded('apex'), isFalse);
    expect(themeById('apex').name, 'Apex');
  });

  test('a copy the catalogue withdraws falls back to the bundled one, the rider told once and kept on Apex', () async {
    ThemeChoice.load().switchTo('apex').save();
    await boot();
    await keepFromGallery(2);
    expect(drawnByCopy(2), isTrue);
    await restart(withdrawn: [CatalogWithdrawnPack.pack(galleryPackSpace, 'apex', maxVersion: 2)]);
    await pumpEventQueue();
    expect(isSuperseded('apex'), isFalse);
    expect(c.read(chosenSkinProvider).name, 'Apex');
    expect(c.read(storedThemeIdProvider), 'apex');
    expect(store().index().single.setAside, isTrue);
    final notice = c.read(themeWithdrawalProvider);
    expect(notice?.name, "Apex 2's update");
    c.read(themeWithdrawalProvider.notifier).ok();
    await restart(withdrawn: [CatalogWithdrawnPack.pack(galleryPackSpace, 'apex', maxVersion: 2)]);
    await pumpEventQueue();
    expect(c.read(themeWithdrawalProvider), isNull, reason: 'told once');
  });

  test('a copy withdrawn at boot falls back without moving the rider to Classic', () async {
    ThemeChoice.load().switchTo('apex').save();
    await boot();
    await keepFromGallery(2);
    final e = store().index().single;
    c.dispose();
    up = false;
    PackRegistry.atBoot(store: store());
    expect(isSuperseded('apex'), isTrue);
    final catalogue = jsonEncode({
      'schema': 1,
      'issued': 1,
      'apps': [],
      'withdrawnPacks': [
        {'sha256': e.sha256},
      ],
    });
    ThemeWithdrawal.atBoot(bundledJson: catalogue, store: store());
    expect(store().index().single.setAside, isTrue);
    expect(isSuperseded('apex'), isFalse);
    expect(themeById('apex').name, 'Apex');
    expect(ThemeChoice.load().theme, 'apex');
    expect(WithdrawnNotice.fromPrefs()?.theme, 'apex');
  });

  test('Go back to the built-in version: the stored copy goes, the bundled one is drawn, the choice stays', () async {
    ThemeChoice.load().switchTo('apex').save();
    await boot();
    await keepFromGallery(2);
    c.read(packInboxProvider.notifier).remove('apex');
    expect(store().index(), isEmpty);
    expect(isSuperseded('apex'), isFalse);
    expect(themeById('apex').name, 'Apex');
    expect(c.read(chosenSkinProvider).name, 'Apex');
    expect(c.read(storedThemeIdProvider), 'apex');
    await serve(url, issued: 2, packs: {'apex@2': apex()});
    await c.read(galleryProvider.notifier).refresh();
    expect(c.read(galleryProvider.notifier).offered.single.id, 'apex', reason: 'offered again over the bundled copy');
  });

  test('from the companion, a gallery copy of a built-in id is staged as the same update, never a duplicate', () async {
    await boot();
    final b = apex();
    final index = await serve('https://unused.example/index.json', issued: 3, packs: {'apex@2': b});
    final sha = sha256Hex(b);
    Directory('${inbox.path}/theme-packs').createSync(recursive: true);
    File('${inbox.path}/theme-packs/$sha.odtheme').writeAsBytesSync(b);
    File('${inbox.path}/theme-packs/index.json').writeAsBytesSync(index);
    File('${inbox.path}/theme-packs/index.json.sig').writeAsStringSync(await sign(index));
    File('${inbox.path}/theme-pack-pending.json').writeAsStringSync(jsonEncode({
      'v': 1,
      'packs': [{'sha256': sha, 'space': galleryPackSpace, 'sourceName': 'OpenDash gallery'}],
      'try': sha,
    }));
    await c.read(packInboxProvider.notifier).look();
    expect(store().index(), isEmpty);
    expect(store().staged()?.storedId, 'apex');
    expect(c.read(themeTrialProvider)?.to, 'apex@next');
    expect(c.read(installedThemesProvider), isEmpty);
    c.read(themeTrialProvider.notifier).keep();
    expect(store().index().single.storedId, 'apex');
    expect(drawnByCopy(2), isTrue);
  });

  test('from the companion without a gallery index, a built-in id is refused', () async {
    await boot();
    final b = apex();
    final sha = sha256Hex(b);
    Directory('${inbox.path}/theme-packs').createSync(recursive: true);
    File('${inbox.path}/theme-packs/$sha.odtheme').writeAsBytesSync(b);
    File('${inbox.path}/theme-pack-pending.json').writeAsStringSync(jsonEncode({
      'v': 1,
      'packs': [{'sha256': sha, 'space': '1234567890abcdef', 'sourceName': 'Phone'}],
      'try': null,
    }));
    await c.read(packInboxProvider.notifier).look();
    expect(store().index(), isEmpty);
    expect(store().staged(), isNull);
  });

  test('minOpenDash is held: a copy for a newer OpenDash is not fetched', () async {
    BuildInfo.number = 5;
    addTearDown(() => BuildInfo.number = null);
    await serve(url, issued: 1, packs: {'apex@2': apex(minOpenDash: 99)}, minOpenDash: 99);
    await boot();
    final g = c.read(galleryProvider.notifier);
    await g.get(g.offered.single);
    expect(c.read(themeTrialProvider), isNull);
    expect(c.read(toastProvider)!.message, contains('needs a newer OpenDash'));
    expect(await c.read(packInboxProvider.notifier).installBytes(apex(minOpenDash: 99), space: galleryPackSpace, sourceName: 'Gallery', gallery: true), isNull);
  });

  test('the announcement counts a built-in theme\'s newer version, once per version', () async {
    TrustedClock.wall = () => DateTime(2026, 12, 8, 10);
    await serve(url, issued: 1, packs: {'apex@1': apex(version: 1)});
    await boot();
    expect(c.read(galleryOfferProvider), isEmpty, reason: 'the version it already has is not news');
    await serve(url, issued: 2, packs: {'apex@2': apex()});
    await c.read(galleryProvider.notifier).refresh();
    expect(c.read(galleryOfferProvider), ['apex']);
    expect(c.read(galleryOfferBatchProvider), ['apex']);
    c.read(galleryOfferProvider.notifier).notNow();
    await serve(url, issued: 3, packs: {'apex@2': apex()});
    await c.read(galleryProvider.notifier).refresh();
    expect(c.read(galleryOfferProvider), isEmpty, reason: 'told of once');
    await serve(url, issued: 4, packs: {'apex@3': apex(version: 3)});
    await c.read(galleryProvider.notifier).refresh();
    expect(c.read(galleryOfferProvider), ['apex']);
  });

  testWidgets('More themes labels a built-in theme\'s newer version Update, with the version in use', (tester) async {
    await tester.runAsync(() async {
      await serve(url, issued: 1, packs: {'apex@2': apex()});
      await boot();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MediaQuery(
        data: MediaQueryData(size: Size(1280, 768)),
        child: Directionality(textDirection: TextDirection.ltr, child: SingleChildScrollView(child: MoreThemes())),
      ),
    ));
    await tester.pump();
    Finder k(String id) => find.byKey(ValueKey(id));
    expect(find.descendant(of: k('gallery-get-apex'), matching: find.text('Update')), findsOneWidget);
    expect(find.text('Version 2 is out; you have 1'), findsOneWidget);
    await tester.runAsync(() async => c.dispose());
    up = false;
  });
}
