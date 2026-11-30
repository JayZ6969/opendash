import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/app_catalog.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/build_info.dart';
import 'package:opendash/screens/apps/app_launcher_screen.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/ota_state.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/theme/dash_theme.dart';
import 'package:opendash/widgets/gauges/speed_dial.dart';
import 'package:opendash/widgets/overlays/nav_bar.dart';

void main() {
  late ProviderContainer container;
  VehicleNotifier v() => container.read(vehicleProvider.notifier);
  Finder k(String id) => find.byKey(ValueKey(id));

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
    await tester.pump();
    container = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    v().setLocked(false);
    // The unlock raises the handlebar hint; let it expire before tapping.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('nav bar slides in on the dashboard only and closes with a toast', (tester) async {
    await pumpApp(tester);
    AnimatedPositioned bar() => tester.widget<AnimatedPositioned>(
          find.ancestor(of: k('nav-bar'), matching: find.byType(AnimatedPositioned)).first,
        );
    expect(bar().bottom, 72 - NavBar.height);
    v().setNavActive(true);
    await settle(tester);
    expect(bar().bottom, 72);
    expect(find.text('Turn right onto MG Road'), findsOneWidget);
    expect(find.text('400 m'), findsOneWidget);
    expect(find.text('7.6 km · 23 min'), findsOneWidget);
    expect(find.text('14 min'), findsNothing, reason: 'no separate eta next to the totals');
    expect(tester.widget<TurnIcon>(find.byType(TurnIcon)).kind, TurnKind.right);
    v().setNavDirection('Arrive at destination');
    await settle(tester);
    expect(tester.widget<TurnIcon>(find.byType(TurnIcon)).kind, TurnKind.arrive);

    v().setCharging(true);
    await settle(tester);
    expect(k('nav-bar'), findsNothing, reason: 'charging screen has no nav bar');
    v().setCharging(false);
    await settle(tester);
    await tester.tap(k('nav-close'));
    await settle(tester);
    expect(container.read(vehicleProvider).navActive, isFalse);
    expect(find.text('Navigation dismissed'), findsOneWidget);
  });

  testWidgets('apps launcher shows catalog cards with status and coming-soon label', (tester) async {
    await pumpApp(tester);
    v().setSpeed(20);
    await tester.pump();
    expect(k('status-apps'), findsNothing);
    v().setSpeed(0);
    await tester.pump();
    await tester.tap(k('status-apps'));
    await settle(tester);
    expect(container.read(appLauncherOpenProvider), isTrue);
    // Opens on what may stay open on the move.
    expect(container.read(appsSectionProvider), AppSection.ride);
    // On Apps: the dashboard's shortcut key under it says Maps as well.
    for (final name in ['Android Auto', 'CarPlay', 'Maps']) {
      expect(find.descendant(of: find.byType(AppLauncherScreen), matching: find.text(name)), findsOneWidget);
    }
    expect(find.text('Browser'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('Screen Mirror'), findsNothing);
    // Every tile says what it is for, in words.
    expect(k('app-description-carplay'), findsOneWidget);
    expect(find.text('Needs an iPhone'), findsOneWidget);
    final screen = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
    void onGlass(AppSection section) {
      final tiles = [
        for (final a in appCatalog.where((a) => a.section == section && a.shownWith(container.read(appManagerProvider)[a.id], build: BuildInfo.number ?? 0, beta: false)))
          tester.getRect(k('app-${a.id}')),
      ];
      expect(tiles, isNotEmpty);
      for (final t in tiles) {
        expect(screen.contains(t.topLeft) && screen.contains(t.bottomRight - const Offset(0.5, 0.5)), isTrue, reason: '$section $t');
      }
    }

    onGlass(AppSection.ride);
    await tester.tap(k('apps-section-parked'));
    await settle(tester);
    onGlass(AppSection.parked);
    expect(find.text('Browser'), findsNWidgets(2));
    for (final name in ['Brave', 'DuckDuckGo', 'NewPipe', 'Weather', 'Send Files']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(k('app-recommended-brave'), findsOneWidget, reason: 'the browser to pick');
    expect(find.text('Not installed'), findsNWidgets(5));

    await tester.tap(k('apps-section-advanced'));
    await settle(tester);
    onGlass(AppSection.advanced);
    for (final name in ['File Manager', 'Terminal', 'Android Settings']) {
      expect(find.text(name), findsOneWidget);
    }
    // OTA Shield is not offered while it is not installed.
    expect(find.text('OTA Shield'), findsNothing);
    // The stock dashboard is a way out, not an app: its own link.
    expect(k('app-${CatalogApp.stockDashboardId}'), findsOneWidget);
  });

  testWidgets('flipping the channel shows or hides a beta app on Apps', (tester) async {
    final beta = CatalogApp.fromJson({...appCatalog.firstWhere((a) => a.id == 'weather').toJson(), 'channel': 'beta', 'minOpenDash': 0});
    await tester.pumpWidget(ProviderScope(
      overrides: [catalogProvider.overrideWith(() => _Catalog([for (final a in appCatalog) a.id == 'weather' ? beta : a]))],
      child: const OpenDashApp(),
    ));
    await tester.pump();
    container = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    v().setLocked(false);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(k('status-apps'));
    await settle(tester);
    await tester.tap(k('apps-section-parked'));
    await settle(tester);
    expect(k('app-weather'), findsNothing);
    container.read(otaProvider.notifier).setBeta(true);
    await settle(tester);
    expect(k('app-weather'), findsOneWidget);
    container.read(otaProvider.notifier).setBeta(false);
    await settle(tester);
    expect(k('app-weather'), findsNothing);
  });

  testWidgets('theme cards switch the theme and the dial follows', (tester) async {
    await pumpApp(tester);
    expect(tester.widget<SpeedDial>(find.byType(SpeedDial)).theme, DashTheme.light);
    // With auto theme on (the default), a dark style picked at noon waits
    // for the evening: theme_list_test covers that. Off, it is on screen at once.
    container.read(autoDarkModeProvider.notifier).setMode(AutoThemeMode.off);
    container.read(settingsScreenOpenProvider.notifier).open();
    await settle(tester);
    await tester.ensureVisible(k('theme-ember'));
    await settle(tester);
    await tester.tap(k('theme-ember'));
    await tester.pump(const Duration(milliseconds: 700));
    await settle(tester);
    expect(container.read(themeProvider), DashTheme.ember);
    expect(find.text('Style: Ember'), findsOneWidget);
    container.read(settingsScreenOpenProvider.notifier).close();
    await settle(tester);
    expect(tester.widget<SpeedDial>(find.byType(SpeedDial)).theme, DashTheme.ember);
  });

  testWidgets('accent picker reveals presets and applies one', (tester) async {
    await pumpApp(tester);
    container.read(settingsScreenOpenProvider.notifier).open();
    await settle(tester);
    expect(k('accent-popover'), findsNothing);
    await tester.ensureVisible(k('accent-SPORT'));
    await tester.tap(k('accent-SPORT'));
    await settle(tester);
    expect(k('accent-popover'), findsOneWidget);
    await tester.ensureVisible(k('preset-1'));
    await tester.tap(k('preset-1'));
    await settle(tester);
    expect(container.read(themeProvider).sport, accentPresets[1]);
    expect(find.text('SPORT accent updated'), findsOneWidget);
  });

  testWidgets('About credits open the author and repo links as QR codes', (tester) async {
    await pumpApp(tester);
    container.read(settingsScreenOpenProvider.notifier).open();
    await settle(tester);
    await tester.tap(k('section-about'));
    await settle(tester);
    expect(find.text('MoveOS+ Unlocked'), findsNothing);
    expect(find.text('Open-source replacement dashboard for electric scooters'), findsOneWidget);
    await tester.tap(k('about-author'));
    await settle(tester);
    expect(k('qr-card-code'), findsOneWidget);
    expect(find.text('abhijithvijayan.in'), findsOneWidget);
    await tester.tap(k('qr-card-close'));
    await settle(tester);
    await tester.tap(k('about-repo'));
    await settle(tester);
    expect(k('qr-card-code'), findsOneWidget);
    expect(find.text('github.com/abhijithvijayan/opendash'), findsNWidgets(2), reason: 'the About line and the card');
  });
}

class _Catalog extends CatalogNotifier {
  _Catalog(this.apps);
  final List<CatalogApp> apps;
  @override
  List<CatalogApp> build() => apps;

  // The dash reads theme states on every calm stop now (`ThemeWithdrawal`).
  @override
  List<Map<String, Object?>> get themes => parseCatalog(CatalogStore.bundledJson)!.themes;
}
