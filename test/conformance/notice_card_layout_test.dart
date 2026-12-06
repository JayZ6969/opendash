import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/models/catalog_format.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/state/catalog_state.dart';
import 'package:opendash/state/greeting_state.dart';
import 'package:opendash/state/settings_state.dart';
import 'package:opendash/state/theme_state.dart';
import 'package:opendash/state/whats_new.dart';
import 'package:opendash/theme/tokens.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/themes/registry.dart';

import 'dashboard_layout_test.dart' show wcag;
import 'support.dart';

/// The catalogue's notice card, at its longest (a 60-character title, a
/// 280-character text, a 24-character button beside Later), over every
/// theme on its night and its day palette, on both panels: on the glass,
/// nothing under the text floor, buttons at the touch floor, its words
/// readable on its card.
const noticeRegions = ['notice-kind', 'notice-title', 'notice-body', 'notice-dismiss', 'notice-action'];
// Labelled keys: DashTouch.control tall, at least DashTouch.min wide.
const noticeTaps = {'notice-dismiss': (DashTouch.min, DashTouch.control), 'notice-action': (DashTouch.min, DashTouch.control)};

void main() {
  setUpAll(loadDashFonts);

  // Wide letters, so the longest a notice may be is as wide as it gets.
  final longest = <String, Object?>{
    'id': 'longest',
    'kind': 'critical',
    'title': ('Wide ' * 12).trim().padRight(kNoticeTitleMax, 'W'),
    'body': ('Mmm wide words ' * 20).substring(0, kNoticeBodyMax),
    'action': {'type': 'link', 'label': 'W' * kNoticeLabelMax, 'url': 'https://example.org/x'},
    'repeat': 'untilVersion',
    'fixedIn': '99.0.0',
  };
  String catalog() {
    final doc = jsonDecode(File('test/fixtures/catalog/bundled.json').readAsStringSync()) as Map<String, Object?>;
    return jsonEncode({...doc, 'notices': [longest]});
  }

  for (final theme in themeRegistry) {
    for (final palette in [theme.defaultNight, theme.defaultDay!]) {
      for (final profile in profiles) {
        testWidgets('${theme.id}: the longest notice at ${profile.name} on ${palette.id}', (tester) async {
          final d = await Dash.boot(tester, profile, theme: theme, overrides: [bundledCatalogProvider.overrideWithValue(catalog())]);
          d.container.read(themeProvider.notifier).setTheme(palette.palette);
          d.vehicle.setVehicleState(VehicleState.parked);
          await tester.pump(GreetingNotifier.showFor);
          await d.settle();
          expect(tester.takeException(), isNull);
          for (final id in noticeRegions) {
            expect(d.rect(id), isNotNull, reason: id);
          }
          expect(d.overlaps(noticeRegions), isEmpty);
          expect(d.offCanvas([...noticeRegions, 'notice-card']), isEmpty);
          final small = [
            for (final t in find.descendant(of: find.byKey(const ValueKey('notice-card')), matching: find.byType(RichText)).evaluate())
              if (((t.widget as RichText).text.style?.fontSize ?? 0) < DashType.floor) (t.widget as RichText).text.toPlainText(),
          ];
          expect(small, isEmpty);
          for (final MapEntry(key: id, value: (w, h)) in noticeTaps.entries) {
            final r = d.rect(id)!;
            expect(r.width, greaterThanOrEqualTo(w - 1), reason: '$id width');
            expect(r.height, greaterThanOrEqualTo(h - 1), reason: '$id height');
            expect(find.byKey(ValueKey(id)).hitTestable(), findsOneWidget, reason: id);
          }
          // Nothing cut short: every line of its words is drawn.
          for (final id in ['notice-title', 'notice-body']) {
            final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(ValueKey(id)), matching: find.byType(RichText)));
            expect(p.didExceedMaxLines, isFalse, reason: id);
          }
          final card = d.container.read(uiThemeProvider);
          expect(wcag(card.bone, card.inkLift), greaterThanOrEqualTo(4.5), reason: 'its words on its card');
          expect(wcag(card.bone, card.slate), greaterThanOrEqualTo(4.5), reason: 'the main button');
          expect(wcag(card.bone, card.slate), greaterThanOrEqualTo(4.5), reason: 'the other button');
        });
      }
    }
  }

  // Follow updates: the two codes in Settings → About and under What's new,
  // on every theme's night and day palette, both panels.
  final follow = <String, (String, Future<void> Function(Dash))>{
    'Settings → About': (
      'about',
      (d) async {
        d.container.read(settingsScreenOpenProvider.notifier).open();
        await d.settle();
        d.container.read(settingsSectionProvider.notifier).set(SettingsSection.about);
        await d.settle();
        await d.tester.ensureVisible(find.byKey(const ValueKey('about-follow')));
        await d.settle();
      },
    ),
    "What's new": ('whats_new', (d) async => d.container.read(whatsNewListProvider.notifier).open(via: 'about')),
  };
  for (final theme in themeRegistry) {
    for (final palette in [theme.defaultNight, theme.defaultDay!]) {
      for (final profile in profiles) {
        for (final MapEntry(key: name, value: (from, open)) in follow.entries) {
          testWidgets('${theme.id}: follow codes in $name at ${profile.name} on ${palette.id}', (tester) async {
            final d = await Dash.boot(tester, profile, theme: theme);
            d.container.read(themeProvider.notifier).setTheme(palette.palette);
            d.vehicle.setVehicleState(VehicleState.parked);
            await tester.pump(GreetingNotifier.showFor);
            await d.settle();
            await open(d);
            await d.settle();
            expect(tester.takeException(), isNull);
            final ids = [
              for (final n in kFollowLinkNames) ...['follow-$from-$n-code', 'follow-$from-$n-label'],
              if (from == 'whats_new') 'whats-new-follow-text' else ...['about-follow-title', 'about-follow-text'],
            ];
            for (final id in ids) {
              expect(d.rect(id), isNotNull, reason: id);
            }
            expect(d.overlaps(ids), isEmpty);
            expect(d.offCanvas(ids), isEmpty);
            for (final n in kFollowLinkNames) {
              final r = d.rect('follow-$from-$n-code')!;
              expect(r.width, greaterThanOrEqualTo(120 - 0.5), reason: 'scans from the glass');
              expect(r.bottom, lessThanOrEqualTo(768), reason: 'on screen without scrolling further');
            }
            final scope = from == 'about' ? find.byKey(const ValueKey('about-follow')) : find.byKey(const ValueKey('whats-new-follow'));
            final small = [
              for (final t in find.descendant(of: scope, matching: find.byType(RichText)).evaluate())
                if (((t.widget as RichText).text.style?.fontSize ?? 0) < DashType.floor) (t.widget as RichText).text.toPlainText(),
            ];
            expect(small, isEmpty);
            final p = d.container.read(uiThemeProvider);
            for (final ground in [p.ink, p.inkLift]) {
              expect(wcag(p.bone, ground), greaterThanOrEqualTo(4.5), reason: 'labels');
              expect(wcag(p.ash, ground), greaterThanOrEqualTo(4.5), reason: 'handles and the footer line');
            }
          });
        }
      }
    }
  }
}
