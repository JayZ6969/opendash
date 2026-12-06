import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants.dart';
import '../models/catalog_format.dart';
import '../models/release_notes.dart' show compareVersions;
import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../providers/stock_profile.dart';
import '../services/analytics_logger.dart';
import '../services/platform_provider.dart';
import '../services/prefs_service.dart';
import '../services/trusted_clock.dart';
import 'catalog_state.dart';
import 'ota_state.dart';
import 'prompt_turn.dart';
import 'qr_card.dart';
import 'scooter_capabilities.dart';
import 'screen_state.dart';
import 'usage_ping.dart' show generationFor, hardwareFacts;
import 'whats_new.dart' show homeCalmProvider;

/// Whether [n] is for this OpenDash ([version], [beta] channel), this
/// scooter ([generation] '1'..'3' or '' unknown, [moveOs] or null unknown)
/// and this moment ([now], null while the clock cannot be trusted). A
/// notice aimed at a generation or a MoveOS is not shown until the scooter
/// is known, and one with dates not until the clock is.
bool noticeApplies(
  CatalogNotice n, {
  required String version,
  required bool beta,
  required String generation,
  required int? moveOs,
  required DateTime? now,
}) {
  if (n.minVersion != null && compareVersions(version, n.minVersion!) < 0) return false;
  if (n.maxVersion != null && compareVersions(version, n.maxVersion!) > 0) return false;
  if (n.fixedIn != null && compareVersions(version, n.fixedIn!) >= 0) return false;
  if (n.channels != null && !n.channels!.contains(beta ? 'beta' : 'stable')) return false;
  if (n.generations != null && !n.generations!.contains(int.tryParse(generation))) return false;
  if (n.moveos != null && (moveOs == null || !n.moveos!.contains(moveOs))) return false;
  if (n.from != null || n.until != null) {
    if (now == null) return false;
    if (n.from != null && now.isBefore(n.from!)) return false;
    if (n.until != null && !now.isBefore(n.until!)) return false;
  }
  return true;
}

/// The notices to show, in turn: those that [applies], not answered for
/// good ([seen], `once`) nor during this stop ([away]); highest kind first
/// (`kNoticeKinds`), then the newest (later in the file).
List<CatalogNotice> noticeQueue(
  Iterable<CatalogNotice> all, {
  required bool Function(CatalogNotice) applies,
  Set<String> seen = const {},
  Set<String> away = const {},
}) =>
    [
      for (final n in all)
        if (!(n.once && seen.contains(n.id)) && !away.contains(n.id) && applies(n)) n,
    ]..sort((a, b) => a.rank != b.rank ? a.rank.compareTo(b.rank) : b.order.compareTo(a.order));

/// The OpenDash version notices are judged against. Tests override it.
final noticeVersionProvider = Provider<String>((_) => appVersion);

/// The time for a notice's dates, to the minute; null while
/// [TrustedClock.trusted] is false. Looked at every [every].
final noticeNowProvider = NotifierProvider<NoticeNow, DateTime?>(NoticeNow.new);

class NoticeNow extends Notifier<DateTime?> {
  static const every = Duration(seconds: 30);

  @override
  DateTime? build() {
    final timer = Timer.periodic(every, (_) {
      final next = _now();
      if (next != state) state = next;
    });
    ref.onDispose(timer.cancel);
    return _now();
  }

  static DateTime? _now() {
    if (!TrustedClock.trusted) return null;
    final t = TrustedClock.now();
    return DateTime(t.year, t.month, t.day, t.hour, t.minute);
  }
}

/// The scooter as notices aim at it: its generation as the usage ping
/// tells it ('' unknown), and its MoveOS by the stock profile (null unknown).
final noticeScooterProvider = Provider<({String generation, int? moveOs})>((ref) {
  final software = ref.watch(scooterCapabilitiesProvider.select((c) => c.software));
  final type = ref.watch(vehicleProvider.select((v) => v.vehicleType));
  if (software == null) return (generation: '', moveOs: null);
  final device = ref.read(platformServiceProvider).deviceInfo();
  return (
    generation: generationFor(software, android: device['release'] ?? '', screen: hardwareFacts(device)['screen'] ?? '', vehicleType: type),
    moveOs: StockProfile.of(software).moveOs,
  );
});

class NoticesState {
  const NoticesState({this.seen = const {}, this.away = const {}, this.answered = false});

  /// `once` notices answered, kept on the head unit ([PrefsKeys.noticesSeen]).
  final Set<String> seen;

  /// `untilVersion` notices answered during this stop.
  final Set<String> away;

  /// One notice was answered during this stop: the rest wait for the next.
  final bool answered;
}

final noticesProvider = NotifierProvider<NoticesNotifier, NoticesState>(NoticesNotifier.new);

class NoticesNotifier extends Notifier<NoticesState> {
  /// Answered ids kept; the oldest go first past this.
  static const keep = 200;

  @override
  NoticesState build() {
    ref.listen(vehicleProvider.select((v) => !v.locked && v.vehicleState == VehicleState.parked), (_, parked) {
      if (!parked && (state.away.isNotEmpty || state.answered)) state = NoticesState(seen: state.seen);
    });
    return NoticesState(seen: _stored());
  }

  static Set<String> _stored() {
    try {
      final v = jsonDecode(PrefsService.getString(PrefsKeys.noticesSeen, '[]'));
      return {if (v is List) ...v.whereType<String>()};
    } on FormatException {
      return {};
    }
  }

  void _answered(CatalogNotice n) {
    if (n.once) {
      final seen = [...state.seen.where((s) => s != n.id), n.id];
      final kept = seen.length > keep ? seen.sublist(seen.length - keep) : seen;
      PrefsService.setString(PrefsKeys.noticesSeen, jsonEncode(kept));
      state = NoticesState(seen: kept.toSet(), away: state.away, answered: true);
    } else {
      state = NoticesState(seen: state.seen, away: {...state.away, n.id}, answered: true);
    }
  }

  void dismiss(CatalogNotice n) {
    logEvent('notices', 'dismissed', {'id': n.id});
    _answered(n);
  }

  /// The notice's button: Updates (checked now unless an update is already
  /// found), or the address as a QR code.
  void act(CatalogNotice n) {
    final a = n.action;
    if (a == null) return;
    logEvent('notices', 'action', {'id': n.id, 'type': a.type});
    _answered(n);
    switch (a.type) {
      case 'update':
        ref.read(otaScreenOpenProvider.notifier).open();
        if (ref.read(otaProvider).release == null) ref.read(otaProvider.notifier).check();
      case 'link':
        final url = a.url!;
        final u = Uri.parse(url);
        ref.read(qrCardProvider.notifier).show(
              QrCard(
                id: 'notice',
                title: n.title,
                caption: 'Scan with your phone to open this link. It is from the OpenDash project, in the notice you just read.',
                url: url,
                shown: '${u.host}${u.path == '/' ? '' : u.path}',
              ),
              from: 'notice',
            );
    }
  }
}

/// The notice that would come up now: the first of the queue, at a stop in
/// Park on our own calm home screen (`homeCalmProvider`: unlocked, proven
/// stopped, no alert, safety screen, trial, passcode or page in the way),
/// and none answered yet during this stop.
final noticeWantedProvider = Provider<CatalogNotice?>((ref) {
  if (ref.watch(screenStateProvider) != ScreenState.parked || !ref.watch(homeCalmProvider)) return null;
  final state = ref.watch(noticesProvider);
  if (state.answered) return null;
  final all = ref.watch(catalogNoticesProvider);
  if (all.isEmpty) return null;
  final version = ref.watch(noticeVersionProvider);
  final beta = ref.watch(betaChannelProvider);
  final scooter = ref.watch(noticeScooterProvider);
  final now = ref.watch(noticeNowProvider);
  final queue = noticeQueue(
    all,
    seen: state.seen,
    away: state.away,
    applies: (n) => noticeApplies(n, version: version, beta: beta, generation: scooter.generation, moveOs: scooter.moveOs, now: now),
  );
  return queue.firstOrNull;
});

/// [noticeWantedProvider] on its turn (`promptTurnProvider`).
final noticeShownProvider = Provider<CatalogNotice?>((ref) {
  if (ref.watch(promptTurnProvider) != DashPrompt.notice) return null;
  return ref.watch(noticeWantedProvider);
});
