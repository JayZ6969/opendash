import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/catalog_bundled.g.dart';
import 'package:opendash/models/catalog_format.dart';

void main() {
  // The build starts from it: one that does not parse would stop OpenDash.
  test('parses the bundled copy', () {
    final doc = parseCatalog(kBundledCatalogJson)!;
    expect(doc.apps.map((a) => a['id']), containsAll({...kRequiredCatalogIds, ...kLegacyCatalogIds}));
  });

  test('ignores unknown fields', () {
    final doc = parseCatalog('{"schema":1,"issued":2,"x":1,"apps":[{"id":"a","zzz":true}]}');
    expect(doc, isNotNull);
    expect(doc!.issued, 2);
    expect(doc.apps.first['id'], 'a');
  });

  test('rejects a newer schema', () {
    expect(parseCatalog('{"schema":2,"issued":2,"apps":[]}'), isNull);
  });

  test('rejects a schema or issued below 1', () {
    expect(parseCatalog('{"schema":1,"issued":0,"apps":[]}'), isNull);
    expect(parseCatalog('{"schema":1,"issued":-3,"apps":[]}'), isNull);
    expect(parseCatalog('{"schema":0,"issued":2,"apps":[]}'), isNull);
    expect(parseCatalog('{"schema":1,"issued":1,"apps":[]}'), isNotNull);
  });

  test('rejects malformed', () {
    expect(parseCatalog('<html>'), isNull);
    expect(parseCatalog('{}'), isNull);
    expect(parseCatalog('{"schema":1}'), isNull);
    expect(parseCatalog('{"schema":1,"issued":2,"apps":{"id":"a"}}'), isNull);
    expect(parseCatalog('{"schema":1,"issued":2,"apps":["a"]}'), isNull);
    expect(parseCatalog('[1]'), isNull);
  });

  group('themes', () {
    test('a file without themes still reads, with none', () {
      expect(parseCatalog('{"schema":1,"issued":2,"apps":[]}')!.themes, isEmpty);
    });

    test('themes that are not a list reject the file, as apps do', () {
      expect(parseCatalog('{"schema":1,"issued":2,"apps":[],"themes":{"id":"classic"}}'), isNull);
      expect(parseCatalog('{"schema":1,"issued":2,"apps":[],"themes":"classic"}'), isNull);
    });

    test('a theme entry without a string id is dropped on its own', () {
      final doc = parseCatalog(
        '{"schema":1,"issued":2,"apps":[],"themes":[{"id":"classic","name":"Classic"},{"name":"No id"},{"id":7},"apex",{"id":"apex","zzz":1}]}',
      )!;
      expect(doc.themes.map((t) => t['id']), ['classic', 'apex']);
      expect(doc.themes.last['zzz'], 1);
    });

    test('the bundled copy lists classic stable and apex stable from 0.4.0', () {
      final themes = {for (final t in parseCatalog(kBundledCatalogJson)!.themes) t['id']: t};
      expect(isBeta(themes['classic']!), isFalse);
      expect(themes['classic']!['minOpenDash'] ?? 0, 0);
      expect(isBeta(themes['apex']!), isFalse);
      expect(themes['apex']!['minOpenDash'], 40000);
    });
  });

  group('channel', () {
    test('isBeta only for "beta"', () {
      expect(isBeta(const {'channel': 'beta'}), isTrue);
      expect(isBeta(const {'channel': 'stable'}), isFalse);
      expect(isBeta(const {}), isFalse);
      expect(isBeta(const {'channel': 'Beta'}), isFalse);
    });

    test('channelOk: absent, stable or beta; anything else is not', () {
      expect(channelOk(const {}), isTrue);
      expect(channelOk(const {'channel': 'stable'}), isTrue);
      expect(channelOk(const {'channel': 'beta'}), isTrue);
      expect(channelOk(const {'channel': 'nightly'}), isFalse);
      expect(channelOk(const {'channel': 1}), isFalse);
      expect(channelOk(const {'channel': null}), isFalse);
    });

    test('the first channel-aware build is the first catalogue build', () {
      expect(kFirstChannelBuild, 40001);
      expect(kFirstCatalogBuild, 40001);
    });
  });

  group('visibleOn', () {
    const build = 40010;
    bool on(Map<String, Object?> e, {bool beta = false, int b = build}) => visibleOn(e, beta: beta, build: b);

    test('a plain entry is visible to every rider', () {
      expect(on(const {'id': 'a'}), isTrue);
      expect(on(const {'id': 'a'}, beta: true), isTrue);
    });

    for (final flag in ['hidden', 'revoked', 'withdrawn']) {
      test('$flag hides it from both channels; false does not', () {
        expect(on({'id': 'a', flag: true}), isFalse);
        expect(on({'id': 'a', flag: true}, beta: true), isFalse);
        expect(on({'id': 'a', flag: false}), isTrue);
      });
    }

    test('beta entries only for a beta rider; stable for both', () {
      const beta = {'id': 'a', 'channel': 'beta'};
      const stable = {'id': 'a', 'channel': 'stable'};
      expect(on(beta), isFalse);
      expect(on(beta, beta: true), isTrue);
      expect(on(stable), isTrue);
      expect(on(stable, beta: true), isTrue);
    });

    test('minOpenDash against the build', () {
      const e = {'id': 'a', 'minOpenDash': build};
      expect(on(e, b: build - 1), isFalse);
      expect(on(e, b: build), isTrue);
      expect(on(e, b: build + 1), isTrue);
      expect(on(const {'id': 'a'}, b: 0), isTrue, reason: 'no minimum is 0');
    });

    test('a beta entry for a newer build waits for both', () {
      const e = {'id': 'a', 'channel': 'beta', 'minOpenDash': build};
      expect(on(e, beta: true, b: build - 1), isFalse);
      expect(on(e, b: build), isFalse);
      expect(on(e, beta: true, b: build), isTrue);
    });
  });

  group('verifies an openssl signature', () {
    const dir = 'test/fixtures/catalog';
    final body = File('$dir/signed.json').readAsBytesSync();
    final sig = File('$dir/signed.json.sig').readAsStringSync();
    final key = File('$dir/test_key.pub.b64').readAsStringSync();

    test('the signed bytes verify', () async {
      expect(await verifyCatalog(body, sig, key), isTrue);
    });

    test('one byte changed does not', () async {
      final tampered = [...body];
      tampered[tampered.length ~/ 2] ^= 1;
      expect(await verifyCatalog(tampered, sig, key), isFalse);
    });

    test('garbage is false, not an exception', () async {
      expect(await verifyCatalog(body, 'not base64!!', key), isFalse);
      expect(await verifyCatalog(body, sig, 'not base64!!'), isFalse);
      expect(await verifyCatalog(body, base64.encode([1, 2, 3]), key), isFalse);
      expect(await verifyCatalog(body, sig, ''), isFalse);
    });
  });

  test('notOlder', () {
    final doc = parseCatalog('{"schema":1,"issued":5,"apps":[]}')!;
    expect(notOlder(doc, 5), isTrue);
    expect(notOlder(doc, 6), isFalse);
  });
}
