import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/constants.dart';
import 'package:opendash/models/release_notes.dart';

void main() {
  test('versions compare by number, and a beta comes before its release', () {
    expect(compareVersions('0.4.0-beta.1', '0.3.9'), greaterThan(0));
    expect(compareVersions('0.3.10', '0.3.9'), greaterThan(0));
    expect(compareVersions('0.4.0', '0.4.0-beta.2'), greaterThan(0));
    expect(compareVersions('0.4.0-beta.10', '0.4.0-beta.2'), greaterThan(0));
    expect(compareVersions('0.4.0-beta.1', '0.4.0-beta.1'), 0);
    expect(compareVersions('0', '0.3.9'), lessThan(0));
    expect(compareVersions('1.0.0', '0.99.99'), greaterThan(0));
  });

  test('the notes for a version are the newest written for it or before it', () {
    expect(notesFor(appVersion)?.version, appVersion);
    expect(notesFor('0.0.1'), isNull);
    expect(notesFor('99.0.0')?.version, releaseNotes.keys.reduce((a, b) => compareVersions(a, b) > 0 ? a : b));
  });

  test('each list is short enough for a 7-inch screen', () {
    for (final notes in releaseNotes.values) {
      expect(notes.items.length, inInclusiveRange(4, 7), reason: notes.version);
      for (final n in notes.items) {
        expect(n.text.length, lessThanOrEqualTo(90), reason: n.text);
      }
      expect({for (final n in notes.items) n.id}, hasLength(notes.items.length), reason: notes.version);
    }
  });
}
