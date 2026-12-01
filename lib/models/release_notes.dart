/// What a line's "Show me" shows. A line gets one only where tapping it
/// lands on exactly what the line says, on the theme and scooter in use
/// (`showMeLabel`, `test/state/whats_new_show_me_test.dart`).
enum ShowMe {
  /// The theme's trial, from a theme the rider has not kept.
  tryTheme,

  /// The theme's page with this ride and today's figures
  /// (`ThemeTour.panel.trip`).
  tripPage,

  /// True Range's figures in Diagnostics → Battery, while it is on.
  trueRange,

  /// DIY mode's card in Settings → Riding, once the scooter has sent it.
  customRide,

  /// The quick controls, opened as a pull from the top opens them.
  quickControls,

  /// Settings → Connectivity.
  connectivity,
}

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

  /// The low-battery "Got it" the scooter waits for (MoveOS 5 and later).
  lowBatteryAck,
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
  '0.5.0-beta.1': ReleaseNotes('0.5.0-beta.1', [
    // No Show me: the terms come up by themselves, the hotspot key is in
    // the status bar, and the rest lands on no one place.
    ReleaseNote('terms', 'Terms of use: read and accept them once, at a stop, to keep using OpenDash.',
        kind: NoteKind.added),
    ReleaseNote('low-battery-ack', 'Low battery: tap Got it to ride on, as on the stock dashboard.',
        kind: NoteKind.added, needs: NoteNeed.lowBatteryAck),
    ReleaseNote('hotspot', 'A hotspot key beside Wi-Fi: tap to switch it, hold to open its settings.',
        kind: NoteKind.added),
    ReleaseNote('passcode', 'After the right passcode, Settings asks for it again only after two minutes.',
        kind: NoteKind.improved),
    ReleaseNote('telltales', 'Tell-tales in standard colours: turn signals green, high beam blue.',
        kind: NoteKind.improved),
    ReleaseNote('app-list', 'Apps and themes can now arrive between updates; a bad app version is held back.',
        kind: NoteKind.improved),
    ReleaseNote('fixes', 'Memory: OpenDash frees itself when locked; also speed, lock screen and island fixes.',
        kind: NoteKind.fixed),
  ]),
  '0.4.0': ReleaseNotes('0.4.0', [
    ReleaseNote('themes', 'Themes. Try Apex, light by day and dark at night, before you keep it.',
        kind: NoteKind.added, showMe: ShowMe.tryTheme, theme: 'apex'),
    // Apex calls its page Today, Classic Trip: the line names neither.
    ReleaseNote('trip', 'Trip figures: regen shown as km of range, and This ride and Today kept apart.',
        kind: NoteKind.improved, showMe: ShowMe.tripPage),
    ReleaseNote('true-range', "True Range learns from the scooter's own range for each mode.",
        kind: NoteKind.improved, showMe: ShowMe.trueRange),
    ReleaseNote('my-mode', 'DIY mode (My Mode): switch it on and tune it where your scooter allows; it stays set.',
        kind: NoteKind.improved, showMe: ShowMe.customRide, needs: NoteNeed.customRide),
    // Two lines, so each Show me opens its own place: the shade for the
    // pull, Settings for the network's name and Bluetooth.
    ReleaseNote('quick-controls', 'Pull down from the top for quick controls: lights, brightness, Wi-Fi, Bluetooth.',
        kind: NoteKind.improved, showMe: ShowMe.quickControls),
    ReleaseNote('connectivity', "Wi-Fi shows the network's name in Settings; Bluetooth works on Gen 3.",
        kind: NoteKind.improved, showMe: ShowMe.connectivity),
    // No Show me: no one place shows a fix.
    ReleaseNote('fixes', 'The lock screen always comes first; also a trunk shown open, cell colours and more.',
        kind: NoteKind.fixed),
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
