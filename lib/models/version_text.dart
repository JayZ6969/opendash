/// A version a controller has not filled in: empty, or nothing but zeroes
/// and separators ("0.0.0.0"; a Gen 3 head unit sends "0.00.00", logs
/// read 2026-11-29). Not a version, so it gets no row.
bool versionAbsent(String value) => !value.contains(RegExp(r'[1-9A-Za-z]'));

final _sides = RegExp(r'^L-\s*(\S*)\s+R-\s*(\S*)$');

/// The two handlebar controllers' versions (the left and right switch
/// units, `ECU_HBC_L` and `ECU_HBC_R`), which the stock vehicle-data
/// service reads from one CAN frame and sends as one string,
/// "L- 2.2.4.1 R- 2.2.4.1" (`HardwareVersionParser.parserHBCfirmwareVersion`,
/// 4.6.5); null for any other shape.
(String left, String right)? handlebarSides(String value) {
  final m = _sides.firstMatch(value.trim());
  return m == null ? null : (m[1]!, m[2]!);
}

/// The value each version has had most often this session. The scooter
/// resends them all the time and some resends are corrupt: among 89,981
/// Bluetooth versions on the owner's scooter, mostly 9.0.4, came 41.0.4,
/// 9.0.15 and 9.136.15 (logs read 2026-11-29). A version that is all
/// zeroes never displaces one that is not: the owner's scooter sends
/// "L- 0.0.0.0 R- 2.2.4.1" and "L- 2.2.4.1 R- 2.2.4.1" in turn.
class VersionTally {
  /// Corrupt values are few; past this many a new one is not counted.
  static const maxDistinct = 16;

  final _counts = <String, Map<String, int>>{};
  final _leader = <String, String>{};

  /// Counts [value] under [key] and returns the one to show.
  String add(String key, String value) {
    final leader = _leader[key];
    if (versionAbsent(value)) return leader ?? value;
    final counts = _counts.putIfAbsent(key, () => {});
    if (!counts.containsKey(value) && counts.length >= maxDistinct) return leader ?? value;
    final n = counts[value] = (counts[value] ?? 0) + 1;
    if (leader == null || n > counts[leader]!) return _leader[key] = value;
    return leader;
  }

  /// [add] for each side of a handlebar version.
  String addHandlebar(String key, String value) {
    final sides = handlebarSides(value);
    if (sides == null) return add(key, value);
    return 'L- ${add('$key.L', sides.$1)} R- ${add('$key.R', sides.$2)}';
  }
}
