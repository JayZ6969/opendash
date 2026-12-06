import 'prefs_service.dart';

/// Which stored keys belong to the rider who unlocked and which to the head
/// unit, and which rider a profile is.
///
/// A rider is known by a key Kotlin derives from the profile HPMS says is
/// unlocked (`riderIdentity`): a digest, never the profile's own id, and
/// never logged. The owner keeps the plain keys, so their settings from
/// before riders were told apart are theirs as they are; anyone else's
/// per-rider values live under `rider.<key>.` and start as a copy of the
/// owner's. Research: `research/superpowers/plans/progress/per-rider.md`.
abstract final class RiderPrefs {
  static const owner = '';

  /// What the rider chooses for how OpenDash looks and behaves, and the
  /// scooter settings HPMS keeps per profile that OpenDash also stores.
  static const perRider = <String>{
    PrefsKeys.volume,
    PrefsKeys.brightness,
    PrefsKeys.autoBrightnessDay,
    PrefsKeys.autoBrightnessNight,
    PrefsKeys.theme,
    PrefsKeys.customAccent,
    PrefsKeys.themeChoice,
    PrefsKeys.themeLastDark,
    PrefsKeys.themeLastLight,
    PrefsKeys.autoDark,
    PrefsKeys.autoThemeDecision,
    PrefsKeys.use24h,
    PrefsKeys.useMiles,
    PrefsKeys.useFahrenheit,
    PrefsKeys.lockDate,
    PrefsKeys.shortcutKey,
    PrefsKeys.tempsAll,
    PrefsKeys.tripShowsRide,
    PrefsKeys.islandGuide,
    PrefsKeys.sound,
    PrefsKeys.riding,
  };

  /// The head unit's, the scooter's and the install's: updates, catalogue,
  /// helper, diagnostics, analytics, crash and theme recovery, storage
  /// wear, the clock, first-run and What's new, terms, last-known vehicle
  /// data and the VIN, the bus log, Bluetooth, the side stand, the charge
  /// limit.
  static const device = <String>{
    PrefsKeys.projectionMusicAsked,
    PrefsKeys.appInstalledTag,
    PrefsKeys.accessWelcomed,
    PrefsKeys.accessDeclined,
    PrefsKeys.islandRecentApps,
    PrefsKeys.appsRecentClosed,
    PrefsKeys.islandOpened,
    PrefsKeys.islandBackWanted,
    PrefsKeys.helperWanted,
    PrefsKeys.helperDeclinedVersion,
    PrefsKeys.helperDeclinedAt,
    PrefsKeys.helperRefused,
    PrefsKeys.themeSeen,
    PrefsKeys.appsSeen,
    PrefsKeys.themeDot,
    PrefsKeys.whatsNewSeen,
    PrefsKeys.whatsNewVisited,
    PrefsKeys.themeMoved,
    PrefsKeys.themeGuided,
    PrefsKeys.themeStrikes,
    PrefsKeys.themeHangs,
    PrefsKeys.themeSetAside,
    PrefsKeys.themeWithdrawnShown,
    PrefsKeys.themeWithdrawnPending,
    PrefsKeys.chargeHistory,
    PrefsKeys.rideSegments,
    PrefsKeys.chargeLimit,
    PrefsKeys.hillHoldOnOnce,
    PrefsKeys.standBypassConfirmed,
    PrefsKeys.flatCheckPassed,
    PrefsKeys.standBypassIgnored,
    PrefsKeys.analyticsEnabled,
    PrefsKeys.rideSeq,
    PrefsKeys.energyUsedToday,
    PrefsKeys.crashCount,
    PrefsKeys.updateAuto,
    PrefsKeys.updateBeta,
    PrefsKeys.updateEtag,
    PrefsKeys.updateCheckedAt,
    PrefsKeys.updateFound,
    PrefsKeys.updateSeen,
    PrefsKeys.updateSkipped,
    PrefsKeys.catalogJson,
    PrefsKeys.catalogSig,
    PrefsKeys.catalogEtag,
    PrefsKeys.catalogVerified,
    PrefsKeys.appEntry,
    PrefsKeys.appRollback,
    PrefsKeys.passcodeLockoutEnd,
    PrefsKeys.clockLastGood,
    PrefsKeys.ambientHealth,
    PrefsKeys.packSoh,
    PrefsKeys.vin,
    PrefsKeys.vehicleType,
    PrefsKeys.featureAvailable,
    PrefsKeys.customRide,
    PrefsKeys.smartHeadlightPaused,
    PrefsKeys.highBeamOverride,
    PrefsKeys.smartHeadlightOffIsOurs,
    PrefsKeys.phoneCalls,
    PrefsKeys.btOn,
    PrefsKeys.btLastPhone,
    PrefsKeys.fwMode,
    PrefsKeys.fwStockAutoDownloadFirst,
    PrefsKeys.fwRestored,
    PrefsKeys.fwBlockLast,
    PrefsKeys.fwBlockRemovedUnseen,
    PrefsKeys.fwLastNotice,
    PrefsKeys.fwNoticeSeen,
    PrefsKeys.fwVersions,
    PrefsKeys.fwVersionsSeen,
    PrefsKeys.fwChange,
    PrefsKeys.scooterPeaks,
    PrefsKeys.rpmPerKmh,
    PrefsKeys.uncheckedAllowed,
    PrefsKeys.phoneCallsConsent,
    PrefsKeys.usagePing,
    PrefsKeys.usagePingWeek,
    PrefsKeys.usagePingCounted,
    PrefsKeys.usagePingPreparingSeen,
    PrefsKeys.busLog,
    PrefsKeys.busLogMinutesLeft,
    PrefsKeys.storageWarned,
    PrefsKeys.tripHintDone,
    PrefsKeys.termsAccepted,
    PrefsKeys.termsAcceptedVia,
    PrefsKeys.termsDeclined,
    PrefsKeys.termsAcceptedAt,
    PrefsKeys.riderLast,
    PrefsKeys.riderOwner,
    PrefsKeys.ridersKnown,
  };

  static const _ridingPrefix = 'riding_';

  /// Riding switches the scooter keeps for whoever rides it (the stand
  /// bypass and vacation in the VCU, fall and tow detection in the vehicle
  /// service's own preferences), not in a rider's profile.
  static const _deviceRiding = {'sideStandCutOff', 'vacationMode', 'fallDetection', 'tamper'};

  static bool isPerRider(String key) {
    if (key.startsWith(_ridingPrefix)) return !_deviceRiding.contains(key.substring(_ridingPrefix.length));
    return perRider.contains(key);
  }

  static String _prefix(String namespace) => 'rider.$namespace.';

  /// Where [key] is stored for [namespace].
  static String storedAs(String namespace, String key) =>
      namespace == owner || !isPerRider(key) ? key : '${_prefix(namespace)}$key';

  /// The key as callers know it, for one stored under [namespace]; null
  /// for another namespace's.
  static String? callerKey(String namespace, String stored) {
    if (namespace == owner) return stored.startsWith('rider.') ? null : stored;
    final p = _prefix(namespace);
    if (stored.startsWith(p)) return stored.substring(p.length);
    if (stored.startsWith('rider.') || isPerRider(stored)) return null;
    return stored;
  }

  static final _digest = RegExp(r'^[0-9a-f]{1,64}$');

  /// The namespace for a rider known by [key] with HPMS profile [type],
  /// and the owner key to keep; null when nothing can be decided, which
  /// leaves the settings on screen as they are.
  static ({String namespace, String? owner})? resolve({required String? key, required String? type, required String? owner}) {
    if (key == null || !_digest.hasMatch(key)) return null;
    if (key == owner) return (namespace: RiderPrefs.owner, owner: owner);
    if (type == 'OWNER' && owner == null) return (namespace: RiderPrefs.owner, owner: key);
    if (type == null && owner == null) return null;
    return (namespace: key, owner: owner);
  }
}
