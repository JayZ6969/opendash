/// Where a line's "Show me" goes.
enum ShowMe { tryTheme, tripPage, diagnosticsBattery, settingsRiding, settingsConnectivity, settingsVehicleInfo }

/// What a line is, shown as a tag of its own colour before it.
enum NoteKind {
  added('NEW'),
  improved('IMPROVED'),
  fixed('FIXED');

  const NoteKind(this.word);
  final String word;
}

/// What a line needs of the scooter: one that lacks it is not told.
enum NoteNeed {
  /// The rider's own ride mode, DIY or My Mode (MoveOS 5 and later).
  customRide,
}

class ReleaseNote {
  const ReleaseNote(this.id, this.text, {required this.kind, this.showMe, this.theme, this.needs});

  /// Logged with `whats_new.action`; stable across text edits.
  final String id;
  final String text;
  final NoteKind kind;
  final ShowMe? showMe;

  /// For [ShowMe.tryTheme]: the registered theme id.
  final String? theme;

  final NoteNeed? needs;
}

class ReleaseNotes {
  const ReleaseNotes(this.version, this.items);
  final String version;
  final List<ReleaseNote> items;
}

/// What a rider sees after an update, one short list per version, read on
/// a 7-inch screen at a stop: 4 to 7 plain lines, each at most 90 letters.
/// A version with no entry shows the newest entry before it, once.
const releaseNotes = <String, ReleaseNotes>{
  '0.4.0-beta.1': ReleaseNotes('0.4.0-beta.1', [
    ReleaseNote('themes', 'Themes. Try Apex, light by day and dark at night, before you keep it.',
        kind: NoteKind.added, showMe: ShowMe.tryTheme, theme: 'apex'),
    ReleaseNote('trip', 'Trip page: regen shown as km of range, and This ride and Today kept apart.',
        kind: NoteKind.improved, showMe: ShowMe.tripPage),
    ReleaseNote('true-range', "True Range learns from the scooter's own range for each mode.",
        kind: NoteKind.improved, showMe: ShowMe.diagnosticsBattery),
    ReleaseNote('my-mode', 'DIY mode (My Mode): switch it on, set power, top speed, throttle and regen; it stays set.',
        kind: NoteKind.improved, showMe: ShowMe.settingsRiding, needs: NoteNeed.customRide),
    ReleaseNote('connectivity', 'Pull down from the top for quick controls; Wi-Fi shows its name; Gen 3 Bluetooth works.',
        kind: NoteKind.improved, showMe: ShowMe.settingsConnectivity),
    ReleaseNote('lock-screen', 'The lock screen always comes first: nothing you opened stays over it.',
        kind: NoteKind.fixed),
    ReleaseNote('fixes', 'A trunk shown open when shut, cell colours, battery health and more.',
        kind: NoteKind.fixed, showMe: ShowMe.settingsVehicleInfo),
  ]),
};

/// The newest notes written for [version] or a version before it.
ReleaseNotes? notesFor(String version) {
  ReleaseNotes? best;
  for (final n in releaseNotes.values) {
    if (compareVersions(n.version, version) > 0) continue;
    if (best == null || compareVersions(n.version, best.version) > 0) best = n;
  }
  return best;
}

/// Semantic version order: numbers by value, and `1.0.0-beta.2` before
/// `1.0.0`. A missing part counts as 0.
int compareVersions(String a, String b) {
  final (ac, ap) = _split(a);
  final (bc, bp) = _split(b);
  for (var i = 0; i < 3; i++) {
    final d = ac[i].compareTo(bc[i]);
    if (d != 0) return d;
  }
  if (ap.isEmpty || bp.isEmpty) return ap.isEmpty == bp.isEmpty ? 0 : (ap.isEmpty ? 1 : -1);
  for (var i = 0; i < ap.length && i < bp.length; i++) {
    final x = int.tryParse(ap[i]), y = int.tryParse(bp[i]);
    final d = x != null && y != null
        ? x.compareTo(y)
        : x != null
            ? -1
            : y != null
                ? 1
                : ap[i].compareTo(bp[i]);
    if (d != 0) return d;
  }
  return ap.length.compareTo(bp.length);
}

(List<int>, List<String>) _split(String v) {
  final s = v.split('+').first;
  final dash = s.indexOf('-');
  final core = (dash < 0 ? s : s.substring(0, dash)).split('.').map((p) => int.tryParse(p) ?? 0).toList();
  while (core.length < 3) {
    core.add(0);
  }
  return (core, dash < 0 ? const <String>[] : s.substring(dash + 1).split('.'));
}
