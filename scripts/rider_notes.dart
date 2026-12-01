// Prints the rider's part of a GitHub release's text for VERSION: the
// lines of `releaseNotes[VERSION]`, between the markers the update screen
// reads (`riderNotes`, lib/state/ota_state.dart). Plain text, a blank line
// between lines, as builds before 0.5 draw it as it is. Nothing when the
// version has no notes of its own.
//
//   dart run scripts/rider_notes.dart 0.5.0-beta.1
import 'dart:io';

import 'package:opendash/models/release_notes.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run scripts/rider_notes.dart <version>');
    exit(64);
  }
  final notes = releaseNotes[args.single];
  if (notes == null) return;
  stdout.writeln('<!-- app -->');
  for (final n in notes.items) {
    final only = switch (n.needs) {
      null => '',
      NoteNeed.customRide || NoteNeed.lowBatteryAck => ' (MoveOS 5)',
    };
    stdout.writeln('${n.kind.word}  ${n.text}$only\n');
  }
  stdout.writeln('<!-- /app -->');
}
