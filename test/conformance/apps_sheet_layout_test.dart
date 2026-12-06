import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/screens/apps/apps_sheet.dart';
import 'package:opendash/state/app_surface.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/theme/tokens.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/themes/registry.dart';

import 'support.dart';

/// The Apps sheet on both panels, in every theme's night and day palette,
/// over the dash and over another app: nothing under the text floor, off
/// the canvas or on another target, and every target a full one.
void main() {
  setUpAll(loadDashFonts);

  const header = ['apps-sheet-close', 'apps-sheet-search', 'apps-group-all', 'apps-group-store', 'apps-page-next', 'apps-page-prev'];
  const keys = [...header, 'apps-group-ride', 'apps-group-music', 'apps-group-tools', 'apps-sheet-dashboard', 'apps-sheet-back'];

  Future<void> check(Dash d, {required bool overApp}) async {
    final t = d.tester;
    expect(t.takeException(), isNull);
    expect(d.textUnder(DashType.floor), isEmpty);
    expect(d.offCanvas([...keys, 'apps-sheet']), isEmpty);
    expect(d.overlaps(keys), isEmpty);
    for (final k in header) {
      final r = d.rect(k);
      expect(r, isNotNull, reason: k);
      expect(r!.width, greaterThanOrEqualTo(DashTouch.min - 0.5), reason: k);
      expect(r.height, greaterThanOrEqualTo(DashTouch.control - 0.5), reason: k);
    }
    final tile = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('apps-tile-')).first;
    final id = (t.widget(tile).key! as ValueKey<String>).value;
    expect(d.rect(id)!.width, greaterThanOrEqualTo(AppsSheet.icon), reason: id);
    if (overApp) {
      for (final k in ['apps-sheet-dashboard', 'apps-sheet-back']) {
        expect(d.rect(k)!.width, greaterThanOrEqualTo(DashTouch.min - 0.5), reason: k);
        expect(d.rect(k)!.height, greaterThanOrEqualTo(DashTouch.min - 0.5), reason: k);
      }
    }
  }

  for (final theme in themeRegistry) {
    for (final palette in [theme.defaultNight, ?theme.defaultDay]) {
      for (final profile in profiles) {
        testWidgets('the Apps sheet over the dash at ${profile.name}, ${theme.name} ${palette.id}', (tester) async {
          final d = await Dash.boot(tester, profile, theme: theme);
          d.container.read(themeProvider.notifier).show(palette.palette);
          await d.settle();
          d.container.read(appLauncherOpenProvider.notifier).open();
          await d.settle();
          await check(d, overApp: false);
          await tester.tap(find.byKey(const ValueKey('apps-group-store')));
          await d.settle();
          expect(tester.takeException(), isNull);
          expect(d.textUnder(DashType.floor), isEmpty);
        });
      }
    }
  }

  for (final profile in profiles) {
    testWidgets('the Apps sheet over another app at ${profile.name}', (tester) async {
      final d = await Dash.boot(tester, profile);
      d.container.read(appSurfaceProvider.notifier).set(AppSurface.overlay);
      await d.settle();
      expect(find.byType(OverlayAppsSheet), findsOneWidget);
      await check(d, overApp: true);
    });
  }
}
