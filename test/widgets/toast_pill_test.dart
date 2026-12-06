import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/toast_state.dart';
import 'package:opendash/theme/typography.dart';
import 'package:opendash/widgets/overlays/toast_overlay.dart';

import '../conformance/support.dart';

/// 2026-12-01: "Light style: Glacier Light. Auto brings Dark back in a
/// moment" ran out of the pill and the rider never read the end of it.
void main() {
  setUpAll(loadDashFonts);

  Future<RenderParagraph> pill(WidgetTester tester, String message) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: ToastPill(toast: ToastData(id: 0, message: message, type: ToastType.info, duration: const Duration(seconds: 3)))),
      ),
    ));
    return tester.renderObject<RenderParagraph>(find.byKey(const ValueKey('toast-text')));
  }

  testWidgets('a long toast wraps, every word on screen', (tester) async {
    const long = 'Light style: Glacier Light. Auto brings Dark back in a moment, once the preview has run its course';
    final text = await pill(tester, long);
    final widget = tester.widget<Text>(find.byKey(const ValueKey('toast-text')));
    expect(widget.maxLines, isNull);
    expect(widget.overflow, isNot(TextOverflow.ellipsis));
    expect(text.didExceedMaxLines, isFalse);
    expect(text.size.height, greaterThan(40), reason: 'more than one line');
    expect(text.size.height, lessThanOrEqualTo(tester.getSize(find.byType(ToastPill)).height));
    expect(tester.getSize(find.byType(ToastPill)).width, lessThanOrEqualTo(600));
    expect(widget.style!.fontSize, greaterThanOrEqualTo(DashType.floor));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short toast keeps its one-line height', (tester) async {
    await pill(tester, 'Style: Midnight');
    expect(tester.getSize(find.byType(ToastPill)).height, 52);
  });
}
