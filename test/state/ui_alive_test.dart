import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/state/active_theme.dart';
import 'package:opendash/state/ui_alive.dart';
import 'package:opendash/themes/registry.dart';

void main() {
  test('tells Android every second that the UI answers, and with which theme', () {
    fakeAsync((async) {
      final platform = MockPlatformService();
      final c = ProviderContainer(overrides: [
        platformServiceProvider.overrideWithValue(platform),
        chosenSkinProvider.overrideWithValue(themeById('apex')),
      ]);
      c.read(uiAliveProvider);
      async.elapse(const Duration(milliseconds: 3500));
      expect(platform.uiAlives, ['apex', 'apex', 'apex']);

      c.read(themeFailureProvider.notifier).fail(themeById('apex'), StateError('x'));
      async.elapse(const Duration(seconds: 1));
      expect(platform.uiAlives.last, 'classic');

      c.dispose();
      async.elapse(const Duration(seconds: 5));
      expect(platform.uiAlives, hasLength(4));
    });
  });
}
