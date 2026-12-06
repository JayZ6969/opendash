import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/toast_state.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/widgets/overlays/toast_overlay.dart';
import 'package:opendash/widgets/status_bar/status_bar.dart';
import 'package:opendash/widgets/status_bar/overlay_toolbar.dart';

import '../conformance/support.dart';

/// 2026-12-01: "Light style: Glacier Light. Auto brings Dark back in a
/// moment" ran out of the pill and the rider never read the end of it.
/// Since 2026-12-06 a toast sits in the strip's middle: the longest
/// messages OpenDash shows still have every word on screen there.
void main() {
  setUpAll(loadDashFonts);

  ToastData toast(String message) => ToastData(id: 0, message: message, type: ToastType.info, duration: const Duration(seconds: 3));

  Future<RenderParagraph> pill(WidgetTester tester, String message) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: ToastPill(toast: toast(message))),
      ),
    ));
    return tester.renderObject<RenderParagraph>(find.byKey(const ValueKey('toast-text')));
  }

  testWidgets('a long toast in a pill wraps, every word on screen', (tester) async {
    const long = 'Light style: Glacier Light. Auto brings Dark back in a moment, once the preview has run its course';
    final text = await pill(tester, long);
    final widget = tester.widget<Text>(find.byKey(const ValueKey('toast-text')));
    expect(widget.maxLines, isNull);
    expect(text.didExceedMaxLines, isFalse);
    expect(text.size.height, greaterThan(40), reason: 'more than one line');
    expect(tester.getSize(find.byType(ToastPill)).width, lessThanOrEqualTo(600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short toast in a pill keeps its one-line height', (tester) async {
    await pill(tester, 'Style: Midnight');
    expect(tester.getSize(find.byType(ToastPill)).height, 52);
  });

  Future<(RenderParagraph, Text)> strip(WidgetTester tester, String message, {required double room, required double size, required double floor, required double height}) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: room, maxHeight: height),
            child: StripMessage(message: toast(message), size: size, floor: floor, height: height),
          ),
        ),
      ),
    ));
    final key = find.byKey(const ValueKey('toast-text'));
    return (tester.renderObject<RenderParagraph>(key), tester.widget<Text>(key));
  }

  // The room between the strip's groups, parked (Apps and Settings in the
  // right group) with no lamp lit: 1280 - 96 - 5 x 64 - 4 - (128 + 16).
  const stripRoom = 716.0;
  // The toolbar, between the back target and the clock, battery and icons.
  const toolbarRoom = 1280 - OverlayToolbar.messageLeft - 16 - 230 - 72;

  testWidgets('a short toast in the strip at the clock\'s size, on one line', (tester) async {
    final (p, w) = await strip(tester, 'Hill hold on', room: stripRoom, size: DashText.clock.fontSize!, floor: DashType.ridingValue, height: StatusBar.height);
    expect(w.style!.fontSize, DashText.clock.fontSize);
    expect(w.maxLines, 1);
    expect(p.didExceedMaxLines, isFalse);
  });

  const dash = [
    'Park on level ground to turn on hill hold',
    'Scooter did not confirm Vacation mode',
    "The scooter didn't unlock. Wake it and try again",
    'Restarting OpenDash in 12 s to free memory (1024 MB in use). Touch to wait',
    'OpenDash restarted to free memory (it was using 1024 MB)',
    'The scooter did not answer. Check the values after the next unlock',
    "This scooter doesn't allow the side stand bypass. Sensor back on",
    "Couldn't alert your emergency contacts. Call 112 in an emergency",
    "Touch isn't working. Lock and try again, or restart",
    'Bluetooth connected: a phone with a long name',
  ];
  for (final m in dash) {
    testWidgets('in the strip, every word: "$m"', (tester) async {
      final (p, w) = await strip(tester, m, room: stripRoom, size: DashText.clock.fontSize!, floor: DashType.ridingValue, height: StatusBar.height);
      expect(w.style!.fontSize, greaterThanOrEqualTo(DashType.ridingValue));
      expect(p.didExceedMaxLines, isFalse);
      expect(tester.getSize(find.byKey(const ValueKey('toast'))).width, lessThanOrEqualTo(stripRoom));
      expect(tester.takeException(), isNull);
    });
  }

  const menus = [
    'Allow "OpenDash: music from CarPlay and Android Auto" to see YouTube Music\'s music on the dashboard, then come back',
    "This scooter's software can't be restarted from here. Use the stock dashboard: Settings → Reboot Scooter.",
    'Allow OpenDash to display over other apps, so there is a way back from Google Maps',
    'Not opening Google Maps: without the permission there is no way back',
  ];
  for (final m in menus) {
    testWidgets('in the toolbar, every word: "$m"', (tester) async {
      final (p, w) = await strip(tester, m, room: toolbarRoom, size: 22, floor: DashType.floor, height: OverlayToolbar.height);
      expect(w.style!.fontSize, greaterThanOrEqualTo(DashType.floor));
      expect(p.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('past two lines the end is cut, never off the strip', (tester) async {
    final (p, w) = await strip(tester, 'word ' * 60, room: 400, size: DashText.clock.fontSize!, floor: DashType.ridingValue, height: StatusBar.height);
    expect(w.maxLines, 2);
    expect(w.overflow, TextOverflow.ellipsis);
    expect(p.didExceedMaxLines, isTrue);
    expect(tester.getSize(find.byKey(const ValueKey('toast'))).height, StatusBar.height);
    expect(tester.takeException(), isNull);
  });
}
