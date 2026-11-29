import '../constants.dart';

/// Where a tile is on Apps, in words a rider without Android knowledge can
/// follow: what may stay open on the move, what waits for a stop, and what
/// is for people who know Android (behind the passcode).
enum AppSection {
  ride('For the ride', 'These stay open while you ride, with your speed at the top of the screen.'),
  parked('When parked', 'These open when the scooter is stopped, and close when you ride off.'),
  advanced('Advanced', 'For people who know Android. Each one asks for your passcode.');

  const AppSection(this.label, this.explainer);
  final String label;
  final String explainer;
}

enum AppStatus {
  notInstalled,

  /// Waiting its turn: downloads run one at a time.
  queued,
  downloading,

  /// Downloaded and checked; Android's installer has not been opened for
  /// it yet (the scooter was moving or locked, or the rider backed out).
  ready,
  installing,
  installed,
  updateAvailable;

  /// On the head unit and able to be opened.
  bool get present => this == installed || this == updateAvailable;
}

class CatalogApp {
  const CatalogApp({
    required this.id,
    required this.name,
    required this.package,
    required this.description,
    required this.releaseUrl,
    required this.license,
    this.signer = '',
    this.requiresPhone,
    this.comingSoon = false,
    this.systemApp = false,
    this.projection = false,
    bool usableWhileRiding = false,
    this.passcode = false,
    this.asset = '',
    this.appName = '',
    this.abiAssets = const {},
    this.shortName = '',
    this.hiddenUnlessInstalled = false,
    this.previews = false,
    this.releaseTitle = '',
    this.releasesToSearch = 15,
    this.recommended = false,
  }) : usableWhileRiding = usableWhileRiding || projection;

  /// The one to pick where two tiles do the same thing (Brave over
  /// DuckDuckGo, whose engine a head unit may not have).
  final bool recommended;

  /// Which part of Apps the tile is in, from what the app may do: for the
  /// ride if it may stay open on the move, advanced if it needs the
  /// passcode, otherwise for a stop. The stock dashboard has a link of its
  /// own and is in none.
  AppSection? get section => id == stockDashboardId
      ? null
      : usableWhileRiding
          ? AppSection.ride
          : passcode
              ? AppSection.advanced
              : AppSection.parked;

  /// The project publishes nothing but pre-releases (DiPlay's "public
  /// preview"), so one is what it offers. Everywhere else a pre-release is
  /// never installed: not one GitHub flags, and not one whose tag says so
  /// (`v.4.10-beta2`, which Headunit Revived does not flag).
  final bool previews;

  /// A pattern the release title must match, for a project whose channels
  /// share one release list and one signing key and differ only in name:
  /// Brave's `Release v1.100.59`, among its `Nightly` and `Beta` builds
  /// (a different package each, so the wrong one is refused only after the
  /// download).
  final String releaseTitle;

  /// How many recent releases are looked through: Brave publishes about
  /// five nightly and beta builds a day and a release every few days.
  final int releasesToSearch;

  /// The newest of [releases] (newest first) that this app is installed
  /// from: on its channel and carrying its APK.
  Release? offered(List<Release> releases) {
    for (final r in releases) {
      if (r.asset == null) continue;
      if (releaseTitle.isNotEmpty && !RegExp(releaseTitle).hasMatch(r.title)) continue;
      if (!previews && (r.prerelease || versionParts(r.version).pre.isNotEmpty)) continue;
      return r;
    }
    return null;
  }

  /// Not offered: left off Apps (and, for OTA Shield, Settings → Updates)
  /// unless it is already on the head unit or on its way, so a rider who
  /// has it keeps it.
  final bool hiddenUnlessInstalled;

  bool shownWith(AppStatus? status) =>
      !hiddenUnlessInstalled || (status != null && status != AppStatus.notInstalled);

  /// For a button no wider than the boot button, where the full name was
  /// shrunk to fit: "Android Settings" came out about 11 px high on the
  /// dashboard's way back, too small to read.
  final String shortName;

  /// The name for a narrow button: at most [chipNameMax] characters.
  String get chipName => shortName.isEmpty ? name : shortName;
  static const chipNameMax = 8;

  static const stockDashboardId = 'stock-dashboard';
  static const androidSettingsId = 'android-settings';
  static const otaShieldId = 'ota-shield';

  final String id;
  final String name;
  final String package;
  final String description;
  final String releaseUrl;

  /// Lower-case SHA-256 of the certificate the app's releases are signed
  /// with. This is what an install is held to: the newest release of
  /// [releaseUrl] is downloaded, and installed only if it is [package] and
  /// signed with this certificate. No version and no file is named here, so
  /// a new release needs no new OpenDash; what is trusted is the developer's
  /// key. An entry without one is not installable at all. To read a
  /// certificate, run `apksigner verify --print-certs` on a release APK.
  final String signer;
  final String license;
  final String? requiresPhone;
  final bool comingSoon;

  /// Part of the system image: always installed, nothing to download.
  final bool systemApp;

  /// Phone projection (Android Auto, CarPlay): the phone's own screen, with
  /// its music and its wireless link. Always [usableWhileRiding]; ask this
  /// only for what is true of a phone and not of navigation on the head
  /// unit (the music access, a Bluetooth link let go for Wi-Fi).
  final bool projection;

  /// An app for the ride (navigation: phone projection, Maps): it may be
  /// opened and stays in front on the move, with the island over it as the
  /// speedometer and as the surface for prompts. Everything else waits for
  /// a stop. A lock, a red alert the island cannot show and the emergency
  /// screens still take the display from it.
  final bool usableWhileRiding;

  /// Opens only after the passcode (Android Settings can change the home
  /// app, disable apps, or reset the head unit).
  final bool passcode;

  /// The release asset to download, as a pattern its whole file name must
  /// match, for projects that publish several APKs in one release (a
  /// pattern, because the name carries the version). Empty: the first one
  /// that is not a debug build.
  final String asset;

  /// A smaller build for one processor type, by ABI name, for projects that
  /// publish one. [asset] is the build that runs anywhere and is what a head
  /// unit not listed here gets: OpenDash is installed on scooters of more
  /// than one generation.
  final Map<String, String> abiAssets;

  /// The asset pattern for a head unit that supports [abis], most preferred
  /// first.
  String assetFor(List<String> abis) {
    for (final abi in abis) {
      final pattern = abiAssets[abi];
      if (pattern != null) return pattern;
    }
    return asset;
  }

  /// What the app itself is called, shown under [name] when the tile is
  /// named for what it does ("Browser", by DuckDuckGo).
  final String appName;

  /// Where its releases are published, as the rider is told before an
  /// install.
  String get source => releaseUrl.startsWith('https://codeberg.org/') ? 'Codeberg' : 'GitHub';

  /// Fetched and installed by OpenDash, as opposed to part of the image.
  bool get downloadable => !systemApp && !comingSoon;

  /// Has a signing certificate to hold a download to.
  bool get pinned => signer.length == 64;
}

class Release {
  const Release({required this.version, required this.title, required this.prerelease, this.asset, this.size});

  /// The tag without its `v` / `v.`.
  final String version;
  final String title;
  final bool prerelease;

  /// The APK this app would be downloaded as; null when the release has none.
  final String? asset;

  /// That APK's size in bytes, where GitHub says.
  final int? size;
}

/// The numbers a version starts with, and its pre-release label if it has
/// one. Any other label is the name of a build, not a version: Organic
/// Maps tags `2026.11.11-39-android` and calls the app `2026.11.11-39-Web`,
/// which was once offered as an update to itself. A pre-release label does
/// count: an installed 4.0.0-beta2 is not the 4.0.0 release.
({String numbers, String pre}) versionParts(String v) {
  v = v.replaceFirst(RegExp(r'^[vV]\.?'), '');
  final numbers = RegExp(r'^[0-9]+(?:[.\-][0-9]+)*').stringMatch(v) ?? '';
  final pre =
      RegExp(r'(alpha|beta|rc|pre|dev)[.\-]?[0-9]*', caseSensitive: false).stringMatch(v.substring(numbers.length)) ?? '';
  return (numbers: numbers, pre: pre.toLowerCase());
}

const otaShieldPackage = 'com.hxmst.otablocker';

// Every signer below was read with `apksigner verify --print-certs` from a
// release APK downloaded from the project's GitHub releases. For the first
// six, that file's SHA-256 equalled the checksum the catalog pinned
// before. None
// but Android Auto and CarPlay has been installed on the scooter.
const appCatalog = [
  CatalogApp(
    id: 'android-auto',
    name: 'Android Auto',
    shortName: 'Auto',
    package: 'com.andrerinas.headunitrevived',
    description: "Your Android phone's maps, music and calls on this screen",
    releaseUrl: 'https://github.com/andreknieriem/open-headunit/releases',
    signer: '615bc3c7a74839918d01517e49397f503a5473f89266af55a26d485c1e86155d',
    license: 'AGPL-3.0',
    appName: 'Headunit Revived',
    requiresPhone: 'Needs an Android phone',
    projection: true,
  ),
  CatalogApp(
    id: 'carplay',
    name: 'CarPlay',
    package: 'com.shihab.diplay',
    description: "Your iPhone's maps, music and calls on this screen",
    releaseUrl: 'https://github.com/shihabal3amri/DiPlay/releases',
    signer: '87b38b12788dcb202a961215f2572e30ec2dc9d8ef4bc070d05f77e49291a363',
    license: 'GPL-3.0',
    appName: 'DiPlay',
    requiresPhone: 'Needs an iPhone',
    projection: true,
    previews: true,
  ),
  // None of the nine below is phone projection. Moving off returns to the
  // dashboard as it does from Android Settings, from all but Maps.
  // Two browsers. Brave draws pages with its own engine; DuckDuckGo with
  // Android's WebView, which on a head unit nothing updates, and it has
  // been reported crashing (2026-11-30). Brave's arm64 "Universal" APK is
  // the smaller of its two 64-bit builds (213 MB against 367 MB for
  // "Mono"); `BraveMonoarm` is its only 32-bit one. Both need Android 10
  // (minSdk 29). Every Brave channel is signed with the same key and
  // published in the same list, so the title is what picks the release.
  // Signer read on 2026-11-30 from 1.100.59 (Release, com.brave.browser)
  // and the 1.102.48 nightly: the same certificate.
  CatalogApp(
    id: 'brave',
    name: 'Browser',
    appName: 'Brave',
    package: 'com.brave.browser',
    description: 'Browse websites. Works on every scooter',
    releaseUrl: 'https://github.com/brave/brave-browser/releases',
    signer: '9c2db70513515fdbfbbc585b3edf3d7123d4dc67c94ffd306361c1d79bbf18ac',
    license: 'MPL-2.0',
    asset: r'BraveMonoarm\.apk',
    abiAssets: {'arm64-v8a': r'Bravearm64Universal\.apk'},
    releaseTitle: r'^Release v',
    releasesToSearch: 100,
    recommended: true,
  ),
  CatalogApp(
    id: 'browser',
    name: 'Browser',
    appName: 'DuckDuckGo',
    package: 'com.duckduckgo.mobile.android',
    description: 'Browse websites privately. Smaller, but may not open on every scooter',
    releaseUrl: 'https://github.com/duckduckgo/Android/releases',
    signer: 'bb7bb31c573c46a1da7fc5c528a6acf432108456feec50810c7f33694eb3d2d4',
    license: 'Apache-2.0',
  ),
  CatalogApp(
    id: 'maps',
    name: 'Maps',
    package: 'app.organicmaps.web',
    description: 'Maps and directions that work without the internet',
    releaseUrl: 'https://github.com/organicmaps/organicmaps/releases',
    signer: 'b9c7ae79a5a90270df08a132e536b9c666f5bef1f59b304fcecf8687865e4b5b',
    license: 'Apache-2.0',
    appName: 'Organic Maps',
    usableWhileRiding: true,
  ),
  CatalogApp(
    id: 'newpipe',
    name: 'NewPipe',
    package: 'org.schabi.newpipe',
    description: 'Watch YouTube while parked or charging',
    releaseUrl: 'https://github.com/TeamNewPipe/NewPipe/releases',
    signer: 'cb84069bd68116bafae5ee4ee5b08a567aa6d898404e7cb12f9e756df5cf5cab',
    license: 'GPL-3.0',
    asset: r'NewPipe_v[0-9.]+\.apk',
  ),
  // Breezy Weather: forecasts and alerts from open sources, no Google
  // services. Signer read on 2026-11-30 from 6.2.2 (`O=Breezy Weather`),
  // the same on the arm64 and the universal APK. "standard" over
  // "freenet", which leaves out the sources that are not free software.
  CatalogApp(
    id: 'weather',
    name: 'Weather',
    package: 'org.breezyweather',
    description: 'The forecast and rain alerts for where you are',
    releaseUrl: 'https://github.com/breezy-weather/breezy-weather/releases',
    signer: '29d435f70aa9aec3c1faff7f7ffa6e15785088d87f06ecfcab9c3cc62dc269d8',
    license: 'LGPL-3.0',
    asset: r'breezy-weather-v[0-9.]+_standard\.apk',
    abiAssets: {'arm64-v8a': r'breezy-weather-arm64-v8a-v[0-9.]+_standard\.apk'},
    appName: 'Breezy Weather',
  ),
  // LocalSend: files from a phone over the same Wi-Fi, no cable, no
  // account. No universal APK: the 32-bit one runs on any head unit, a
  // 64-bit one gets its own. Signer read on 2026-11-30 from 1.19.0
  // (`O=LocalSend`), the same on both.
  CatalogApp(
    id: 'localsend',
    name: 'Send Files',
    shortName: 'Send',
    package: 'org.localsend.localsend_app',
    description: 'Send music, photos and files from your phone over Wi-Fi',
    releaseUrl: 'https://github.com/localsend/localsend/releases',
    signer: '3220c353a73cfbd0c2f3052471c445324cf452bcba26de1c473a52fe5c44e1d6',
    license: 'Apache-2.0',
    asset: r'LocalSend-[0-9.]+-android-arm32v7\.apk',
    abiAssets: {'arm64-v8a': r'LocalSend-[0-9.]+-android-arm64v8\.apk'},
    appName: 'LocalSend',
    requiresPhone: 'Needs the phone app',
  ),
  // Material Files over Amaze: the more starred of the two on GitHub
  // (9,490 against 6,469 when chosen). Behind the passcode, like Android
  // Settings: it reaches every file the head unit lets an app see.
  CatalogApp(
    id: 'file-manager',
    name: 'File Manager',
    shortName: 'Files',
    package: 'me.zhanghai.android.files',
    description: 'See and manage the files stored on the scooter',
    releaseUrl: 'https://github.com/zhanghai/MaterialFiles/releases',
    signer: '873b9b60c77cf7f3cd5fae66d0fe112c4a86973e118ee8a29c346c4c673c97f0',
    license: 'GPL-3.0',
    asset: r'app-release-universal\.apk',
    appName: 'Material Files',
    passcode: true,
  ),
  // Termux's GitHub builds: every asset is named "…github-debug…" and all
  // are signed with the project's shared test key, so the asset is named
  // here. The universal APK runs on any head unit; one that is 64-bit, as
  // a Gen 1 is (`ro.product.cpu.abilist` = arm64-v8a,armeabi-v7a,armeabi),
  // gets the arm64-v8a APK instead, a third of the size.
  // Behind the passcode: it is a shell on the head unit.
  CatalogApp(
    id: 'terminal',
    name: 'Terminal',
    package: 'com.termux',
    description: 'A command line, for Android experts',
    releaseUrl: 'https://github.com/termux/termux-app/releases',
    signer: 'b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1',
    license: 'GPL-3.0',
    asset: r'termux-app_v[0-9.]+\+github-debug_universal\.apk',
    abiAssets: {'arm64-v8a': r'termux-app_v[0-9.]+\+github-debug_arm64-v8a\.apk'},
    appName: 'Termux',
    passcode: true,
  ),
  // OTA Shield, by its own developer (Codeberg, not GitHub): keeps Ola's
  // firmware updates off the scooter with a root daemon on the head unit.
  // OpenDash installs and opens it, reads its status for Settings → Updates
  // (`ota_shield_state.dart`) and can ask it to activate; turning the block
  // off is OTA Shield's alone. Signer read with `apksigner` from v1.0.0
  // (CN=Jacob). Behind the passcode: it can take the block down.
  CatalogApp(
    id: CatalogApp.otaShieldId,
    name: 'OTA Shield',
    shortName: 'Shield',
    package: otaShieldPackage,
    description: 'Stops Ola software updates from being installed',
    releaseUrl: 'https://codeberg.org/pitzel/ota-shield/releases',
    signer: '4244c54f0d5e847d72d9dbbf0db00252040e1cb60806cc7a1f5cccf74fe05adb',
    license: 'GPL-3.0',
    passcode: true,
    // Its block does not hold well yet (2026-11-25): not offered to new
    // riders until it does. Remove to offer it again.
    hiddenUnlessInstalled: true,
  ),
  CatalogApp(
    id: CatalogApp.androidSettingsId,
    name: 'Android Settings',
    shortName: 'Settings',
    package: 'com.android.settings',
    description: 'Wi-Fi, apps, permissions and other system settings',
    releaseUrl: '',
    license: '',
    systemApp: true,
    passcode: true,
  ),
  CatalogApp(
    id: CatalogApp.stockDashboardId,
    name: 'Stock Dashboard',
    shortName: 'Stock',
    package: stockDashboardPackage,
    description: 'Return to the original Ola dashboard',
    releaseUrl: '',
    license: '',
    systemApp: true,
  ),
];
