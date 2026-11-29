/// What OpenDash knows about scooter models, keyed by the number the
/// scooter reports (`INT_PROFILE_VEHICLE_TYPE`). One model has been
/// checked: the S1 Pro Gen 1. Add another only from evidence (a log or a
/// decompile from that model), never from a data sheet guess. The stock
/// apps hold two tables of model numbers that disagree on names, so a
/// name alone is not evidence either.
abstract final class ScooterModel {
  static const _names = {3: 'S1 Pro'};

  /// The model's name, or null for a number nobody has checked.
  static String? nameFor(int? type) => _names[type];

  /// Model numbers OpenDash runs on without asking first: the installed
  /// base on 2026-11-30 (about 620 scooters) reported 1, 2, 3, 5 and 6 on
  /// Gen 1 and Gen 2, and 24, 25 and 26 on Gen 3, ridden without trouble.
  /// Trust, not a name: what each is sold as is still not known.
  static const trusted = {1, 2, 3, 5, 6, 24, 25, 26};

  static final _generation = RegExp(r'^gen(\d+)-');

  /// For Settings: never a guess. A number with no name here is shown as
  /// the number, with the generation of the recorded build the scooter's
  /// own lists matched (`contracts/gen<G>-…`): 24 and 25 came from two
  /// S1 Gen 3 scooters (services 7.1.30 and 7.1.90, logs read 2026-11-29)
  /// and what they are sold as is not known. Whether OpenDash has been
  /// ridden on the software is another matter (`UncheckedScooterDialog`).
  static String label(int? type, StockIdentity? software) {
    if (type == null) return '';
    final name = nameFor(type);
    if (name != null) return name;
    // Only lists read from this scooter say which generation it is: a
    // stand-in was picked by version, and two generations share versions.
    final gen = software?.source == StockIdentity.sourceRead ? _generation.firstMatch(software!.name)?.group(1) : null;
    return gen == null ? 'Type $type' : 'Gen $gen · type $type';
  }
}

/// Which build of the stock vehicle service this scooter has, as Kotlin
/// found out before it bound to it (`hhmis/StockContract.kt`, the
/// `_contract` event). Names only: the numbers stay on the Kotlin side.
class StockIdentity {
  const StockIdentity({
    required this.version,
    required this.source,
    this.name = '',
    this.checked = false,
    this.digest = '',
    this.commands = const {},
    this.states = const {},
  });

  factory StockIdentity.fromEvent(Map<Object?, Object?> e) => StockIdentity(
        version: e['version'] as String? ?? '',
        source: e['source'] as String? ?? sourceAssumed,
        name: e['name'] as String? ?? '',
        checked: e['checked'] == true,
        digest: e['digest'] as String? ?? '',
        commands: {...(e['commands'] as List? ?? const []).whereType<String>()},
        states: {...(e['states'] as List? ?? const []).whereType<String>()},
      );

  /// The lists were read from the service on this scooter.
  static const sourceRead = 'read';

  /// They could not be read; a build recorded for this version stands in.
  static const sourceFixture = 'fixture';

  /// They could not be read and nothing is recorded for this version: the
  /// lists of the build OpenDash was made on are used, which may be wrong.
  static const sourceAssumed = 'assumed';

  /// The service's version as Android reports it; empty when it cannot.
  final String version;
  final String source;

  /// The recorded build these lists are (`contracts/*.json`); empty for
  /// one nobody has recorded.
  final String name;

  /// OpenDash has been ridden on exactly this build.
  final bool checked;
  final String digest;

  /// Every stock command this build has, and every vehicle state.
  final Set<String> commands;
  final Set<String> states;

  /// What the rider's "Use OpenDash here" is remembered under: the lists
  /// themselves when they were read, the version otherwise.
  String get key => source == sourceRead ? 'hhmis:${digest.length > 16 ? digest.substring(0, 16) : digest}' : 'hhmis:$version';
}

/// A build of the stock software or a model number OpenDash has not been
/// checked on, waiting for the rider's answer.
class UncheckedScooter {
  const UncheckedScooter({this.serviceVersion, this.vehicleType, this.source = '', this.known = ''});

  /// Set when the numbered commands are being held for it.
  final String? serviceVersion;
  final int? vehicleType;

  /// [StockIdentity.source] and [StockIdentity.name] of that software.
  final String source;
  final String known;

  @override
  bool operator ==(Object other) =>
      other is UncheckedScooter &&
      other.serviceVersion == serviceVersion &&
      other.vehicleType == vehicleType &&
      other.source == source &&
      other.known == known;

  @override
  int get hashCode => Object.hash(serviceVersion, vehicleType, source, known);
}
