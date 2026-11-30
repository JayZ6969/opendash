import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/screens/apps/app_icons.dart';

/// catalog/catalog.json as it is now: what the App list workflow signs and
/// publishes. Only rules a change has to keep, never which apps are in it,
/// so adding, hiding or changing an app passes. Every other test runs
/// against a frozen copy (test/fixtures/catalog/bundled.json).
void main() {
  final json = File('catalog/catalog.json').readAsStringSync();
  final doc = parseCatalog(json);
  final entries = doc?.apps ?? const <Map<String, Object?>>[];
  String id(Map<String, Object?> e) => '${e['id']}';

  test('parses as a catalogue this build reads', () {
    expect(doc, isNotNull);
  });

  test('every entry reads, its patterns included', () {
    for (final e in entries) {
      expect(() => CatalogApp.fromJson(e), returnsNormally, reason: id(e));
    }
  });

  test('ids and packages are each used once', () {
    final ids = entries.map(id).toList();
    final packages = entries.map((e) => e['package']).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(packages.toSet(), hasLength(packages.length));
  });

  test('the apps the code reads by id, and those of the last build that carried the list, are all there', () {
    final ids = entries.map(id).toSet();
    expect(ids, containsAll(kRequiredCatalogIds), reason: 'these may be hidden, not removed');
    expect(ids, containsAll(kLegacyCatalogIds), reason: 'these may be hidden, not removed');
  });

  test('no system app: only the build adds those', () {
    for (final e in entries) {
      expect(e['systemApp'], isNot(true), reason: id(e));
      expect(id(e), isNot(anyOf(CatalogApp.androidSettingsId, CatalogApp.stockDashboardId)));
    }
  });

  test('every app is pinned to a signing certificate and released where OpenDash can look', () {
    for (final app in entries.map(CatalogApp.fromJson)) {
      expect(app.signer, matches(RegExp(r'^[0-9a-f]{64}$')), reason: '${app.id}: lower-case hex, as Android reports it');
      // The empty-input digest was the mock's placeholder; never a pin.
      expect(app.signer, isNot('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'), reason: app.id);
      // The two release hosts Kotlin knows the API of (`releasesApi`).
      expect(app.releaseUrl, matches(RegExp(r'^https://(github\.com|codeberg\.org)/[^/]+/[^/]+/releases$')), reason: app.id);
      expect(app.license, isNotEmpty, reason: app.id);
      expect(app.description, isNotEmpty, reason: '${app.id}: shown on its tile');
    }
  });

  test('asset patterns name an APK', () {
    for (final app in entries.map(CatalogApp.fromJson)) {
      for (final pattern in [app.asset, ...app.abiAssets.values].where((p) => p.isNotEmpty)) {
        expect(pattern, endsWith(r'\.apk'), reason: app.id);
      }
    }
  });

  test('an icon names a glyph the painter draws', () {
    for (final app in entries.map(CatalogApp.fromJson)) {
      if (app.icon.isNotEmpty) expect(AppIcon.glyphs, contains(app.icon), reason: app.id);
    }
  });
}
