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
