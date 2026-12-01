/// Learns how many `VehicleData.rpm` units this scooter's motor turns per
/// km/h, so the speed check follows the motor and wheel in front of it and
/// not one Gen 1's 0.31.
///
/// A broken speed must not teach itself as normal. A speed frozen at 0
/// gives no sample (both must be well above zero), and one frozen anywhere
/// else sits in one band with the rpm spread all over it. So a ratio is
/// adopted only from [minBands] speed bands of [perBand] samples each,
/// whose medians agree within [bandAgreement] of the whole median, with an
/// interquartile range within [maxSpread] of it.
class RpmRatioLearner {
  RpmRatioLearner({this.adopted = 0});

  /// The ratio in use; 0 while none has been learned.
  double adopted;

  /// Below this the stored rpm is a handful of units (5 at 15 km/h on a
  /// Gen 1) and one unit of rounding moves the ratio by a fifth.
  static const minKmh = 15;

  /// Lower edges of the bands, in km/h.
  static const bands = [15, 30, 50];
  static const minBands = 2;
  static const perBand = 30;
  static const keepPerBand = 120;
  static const bandAgreement = 0.15;
  static const maxSpread = 0.3;

  /// A new estimate replaces an adopted one only this far from it, so the
  /// ratio does not wander with every ride but follows a real change (a
  /// new profile, a head unit moved to another scooter).
  static const readoptBeyond = 0.15;

  /// Assessed every this many new samples, not on every heartbeat.
  static const assessEvery = 10;

  final _samples = [for (final _ in bands) <double>[]];
  int _sinceAssess = 0;
  (int, int)? _last;

  /// Folds one moving reading in. Returns the new ratio when one is
  /// adopted, else null.
  RpmRatio? note(int speed, int rpm) {
    if (speed < minKmh || rpm == 0) return null;
    final pair = (speed, rpm);
    if (pair == _last) return null;
    _last = pair;
    var band = 0;
    while (band + 1 < bands.length && speed >= bands[band + 1]) {
      band++;
    }
    final list = _samples[band];
    // Stored rpm is cut down to a whole unit (4.6.14 and the MoveOS 5
    // profile both divide by 100 and drop the rest): half a unit back.
    list.add((rpm.abs() + 0.5) / speed);
    if (list.length > keepPerBand) list.removeAt(0);
    if (++_sinceAssess < assessEvery) return null;
    _sinceAssess = 0;
    final found = assess();
    if (found == null) return null;
    if (adopted > 0 && (found.ratio - adopted).abs() <= adopted * readoptBeyond) return null;
    final previous = adopted;
    adopted = found.ratio;
    return found.withPrevious(previous);
  }

  /// The estimate the samples so far support, or null.
  RpmRatio? assess() {
    final full = [for (final s in _samples) if (s.length >= perBand) s];
    if (full.length < minBands) return null;
    final all = [for (final s in full) ...s]..sort();
    final median = _at(all, 0.5);
    if (median <= 0) return null;
    final spread = (_at(all, 0.75) - _at(all, 0.25)) / median;
    if (spread > maxSpread) return null;
    for (final s in full) {
      final m = _at([...s]..sort(), 0.5);
      if ((m - median).abs() > median * bandAgreement) return null;
    }
    return RpmRatio(median, all.length, full.length, spread);
  }

  static double _at(List<double> sorted, double q) => sorted[((sorted.length - 1) * q).round()];
}

class RpmRatio {
  const RpmRatio(this.ratio, this.samples, this.bands, this.spread, [this.previous = 0]);
  final double ratio;
  final int samples;
  final int bands;
  final double spread;
  final double previous;

  RpmRatio withPrevious(double p) => RpmRatio(ratio, samples, bands, spread, p);

  /// Kept with a schema so a later change in how it is stored drops it and
  /// learns again, as `ScooterPeaks` does.
  static const _schema = 1;
  static String encode(double ratio) => '$_schema|$ratio';
  static double decode(String raw) {
    final p = raw.split('|');
    if (p.length != 2 || p[0] != '$_schema') return 0;
    final r = double.tryParse(p[1]) ?? 0;
    return r.isFinite && r > 0 ? r : 0;
  }
}
