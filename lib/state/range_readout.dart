import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/battery_health.dart';
import '../providers/mock_provider.dart';
import 'battery_health_state.dart';
import 'format_settings.dart';
import 'riding_settings.dart';
import '../services/analytics_logger.dart';

enum RangeKind { stock, trueRange, limp }

/// The range figure every screen shows, so the lock screen and the home
/// page cannot disagree.
class RangeReadout {
  const RangeReadout({required this.km, required this.kind, this.approx = false, this.stockKm});

  /// Null while the range is not known (no HHMIS value yet, or stale):
  /// render '—'.
  final int? km;
  final RangeKind kind;

  /// Low confidence in the learned figure: shown rounded and dimmed. A
  /// '~' in front of it was a symbol nobody could read.
  final bool approx;

  /// What the screens print: [km], to the nearest 5 while it is [approx].
  int? get shownKm => km == null || !approx ? km : (km! / 5).round() * 5;

  /// The VCU's figure, set only when [km] is the learned one and the two
  /// disagree by more than 10 %. Not on the home screen any more: a tap on
  /// the range shows the VCU's figure whenever the learned one is in use.
  final int? stockKm;

  @override
  bool operator ==(Object other) =>
      other is RangeReadout && other.km == km && other.kind == kind && other.approx == approx && other.stockKm == stockKm;

  @override
  int get hashCode => Object.hash(km, kind, approx, stockKm);
}

/// The learned range replaces the VCU's once [trueRangeOn] and the riding
/// behind it reaches the evidence floor ([TrueRange.replacesStockAt]),
/// approximate below 70 %. In limp mode the VCU's own figure stands: the
/// learned ratio comes from full-power rides, and the VCU has no separate
/// limp estimate (CAN 0x6F4 word 0, once shown here, is the Eco range).
RangeReadout rangeReadout({
  required bool known,
  required bool limp,
  required bool trueRangeOn,
  required TrueRange trueRange,
}) {
  final stock = trueRange.stockRangeKm;
  if (limp) return RangeReadout(km: known ? stock : null, kind: RangeKind.limp);
  final conf = trueRange.confidencePercent;
  if (!trueRangeOn || conf < TrueRange.replacesStockAt) return RangeReadout(km: known ? stock : null, kind: RangeKind.stock);
  if (!known) return const RangeReadout(km: null, kind: RangeKind.trueRange);
  final trueKm = trueRange.trueRangeKm;
  final differs = stock > 0 && (stock - trueKm).abs() / stock * 100 > 10;
  return RangeReadout(
    km: trueKm,
    kind: RangeKind.trueRange,
    approx: conf < 70,
    stockKm: differs ? stock : null,
  );
}

/// The scooter's per-mode figures put on the scale of the range shown above
/// them: True Range learns one km per % for all modes, so each mode's VCU
/// figure is corrected by the same factor as the current mode's.
class ModeRangeScale {
  const ModeRangeScale(this.factor, {this.approx = false});
  final double factor;

  /// As [RangeReadout.approx]: shown to the nearest 5 and dimmed.
  final bool approx;

  /// [vcuKm] as the rider reads it, in km or miles; to the nearest 5 of
  /// that unit while [approx].
  int shown(int vcuKm, bool useMiles) {
    final d = toDisplayDistance((vcuKm * factor).round(), useMiles);
    return approx ? (d / 5).round() * 5 : d;
  }

  @override
  bool operator ==(Object other) => other is ModeRangeScale && other.factor == factor && other.approx == approx;
  @override
  int get hashCode => Object.hash(factor, approx);
}

/// Null while the VCU's figures stand as they are: True Range off, too
/// young, limp, unknown, no VCU figure to scale from, or the rider peeking
/// at the scooter's own figures.
ModeRangeScale? modeRangeScale(RangeReadout readout, {required int stockKm, required bool peeking}) {
  final km = readout.km;
  if (peeking || readout.kind != RangeKind.trueRange || km == null || stockKm <= 0) return null;
  return ModeRangeScale(km / stockKm, approx: readout.approx);
}

final rangeReadoutProvider = Provider<RangeReadout>((ref) {
  final (known, limp) = ref.watch(vehicleProvider.select((v) => (v.rangeKnown, v.limpMode)));
  return rangeReadout(
    known: known,
    limp: limp,
    trueRangeOn: ref.watch(ridingSettingsProvider.select((s) => s.isOn(RidingFeature.predictedRange))),
    trueRange: ref.watch(trueRangeProvider),
  );
});

final rangePeekProvider = NotifierProvider<RangePeek, bool>(RangePeek.new);

/// A tap on the range, on any theme: while the learned range is shown, the
/// scooter's own estimate takes its place, at its size, for [showFor].
class RangePeek extends Notifier<bool> {
  static const showFor = Duration(seconds: 4);
  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    // A peek ends when the learned figure is no longer the one shown.
    ref.listen(rangeReadoutProvider.select((r) => r.kind), (_, kind) {
      if (kind != RangeKind.trueRange) _end();
    });
    return false;
  }

  void tap() {
    if (ref.read(rangeReadoutProvider).kind != RangeKind.trueRange) return;
    uiTap('range-peek');
    _timer?.cancel();
    _timer = Timer(showFor, _end);
    state = true;
  }

  void _end() {
    _timer?.cancel();
    _timer = null;
    if (ref.mounted) state = false;
  }
}
