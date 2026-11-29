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

  test('betas and stables share one order: a beta rider sees the notes of the beta they run, then the stable after', () {
    expect(compareVersions('0.4.0-beta.2', '0.4.0-beta.1'), greaterThan(0));
    expect(compareVersions('0.4.0-alpha.3', '0.4.0-beta.1'), lessThan(0));
    expect(compareVersions('0.4.1-beta.1', '0.4.0'), greaterThan(0));
    expect(notesFor('0.4.0-beta.1')?.version, '0.4.0-beta.1');
    expect(notesFor('0.4.0-beta.2')?.version, '0.4.0-beta.1');
    expect(compareVersions(notesFor('0.4.0')!.version, '0.4.0-beta.1'), greaterThanOrEqualTo(0));
    expect(notesFor('0.4.0-alpha.1'), isNull, reason: 'notes for a later beta are not shown on an earlier build');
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

  // The tag says new, improved or fixed: the line does not say it again.
  test('every line has a kind, and its text does not repeat it', () {
    for (final notes in releaseNotes.values) {
      for (final n in notes.items) {
        expect(n.text, isNot(matches(RegExp(r'^(New|Improved|Fixed)\b', caseSensitive: false))), reason: n.text);
      }
    }
    final kinds = {for (final n in releaseNotes['0.4.0-beta.1']!.items) n.id: n.kind};
    expect(kinds, {
      'themes': NoteKind.added,
      'trip': NoteKind.improved,
      'true-range': NoteKind.improved,
      'my-mode': NoteKind.improved,
      'connectivity': NoteKind.improved,
      'lock-screen': NoteKind.fixed,
      'fixes': NoteKind.fixed,
    });
    expect({for (final k in NoteKind.values) k.word}, {'NEW', 'IMPROVED', 'FIXED'});
  });

  // A MoveOS 4 scooter has no DIY mode: the line, and its Show me, would lead nowhere.
  test('the My Mode line names DIY mode and is only for a scooter that has it', () {
    final n = releaseNotes['0.4.0-beta.1']!.items.singleWhere((n) => n.id == 'my-mode');
    expect(n.needs, NoteNeed.customRide);
    expect(n.text, contains('DIY'));
    expect(n.showMe, ShowMe.settingsRiding);
    expect([for (final n in releaseNotes['0.4.0-beta.1']!.items) if (n.needs != null) n.id], ['my-mode']);
  });
}
