/// A version a controller has not filled in: empty, or nothing but zeroes
/// and separators ("0.0.0.0"; a Gen 3 head unit sends "0.00.00", logs
/// read 2026-11-29). Not a version, so it gets no row.
bool versionAbsent(String value) => !value.contains(RegExp(r'[1-9A-Za-z]'));
