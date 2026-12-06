import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/screens/settings/sections/sound_section.dart';
import 'package:opendash/screens/settings/widgets.dart';
import 'package:opendash/state/sound_settings.dart';

void main() {
  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Material(child: SingleChildScrollView(child: const SoundSection())),
      ),
    ));
    await tester.pump();
  }

  testWidgets('only what HHMIS carries is shown', (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('preset-bolt')), findsOneWidget);
    expect(find.byKey(const ValueKey('preset-eclipse')), findsOneWidget);
    expect(find.text('Media volume'), findsOneWidget, reason: 'music and calls, as stock\'s Sounds page');
    expect(find.text('Motor sound volume'), findsOneWidget);
    expect(find.text('Motor Volume'), findsNothing);
    expect(find.text('Chime volume'), findsOneWidget);
    expect(find.byKey(const ValueKey('sound-mood-note')), findsOneWidget);
    expect(find.text('Sound volume'), findsNothing);
    expect(find.text('System sound'), findsNothing);
    expect(find.byKey(const ValueKey('param-bolt-0')), findsNothing);
    expect(find.byKey(const ValueKey('sound-reset')), findsNothing);
    expect(find.text('MOTOR SOUND'), findsOneWidget);
    expect(find.text('50%'), findsWidgets, reason: 'volumes carry their unit');
    expect(find.byKey(const ValueKey('engine-sound-switch')), findsNothing, reason: 'stock\'s switch reaches nothing; the slider is the switch');
  });

  testWidgets('Motor Sound reads Off at 0 and at a level the scooter hears as 0', (tester) async {
    await pump(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(SoundSection)));
    final n = container.read(soundSettingsProvider.notifier);
    n.setMotorVolume(0);
    await tester.pump();
    SliderRow slider() => tester.widget<SliderRow>(find.byKey(const ValueKey('motor-sound')));
    expect(slider().display, 'Off');
    n.setMotorVolume(3);
    await tester.pump();
    expect(slider().display, 'Off');
    n.setMotorVolume(50);
    await tester.pump();
    expect(slider().display, '50%');
    expect(slider().value, 50);
  });
}
