import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/widgets/hold_repeat.dart';

void main() {
  // Tester, 26.12: holding + on the metronome changed nothing, showed a
  // "Faster" tooltip and turned his music down (the long press vibration).
  testWidgets('holding steps again and again, without a tooltip or a buzz', (
    tester,
  ) async {
    var taps = 0, steps = 0, releases = 0;
    final haptics = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: Row(
              children: [
                HoldRepeat(
                  label: 'Faster',
                  onStep: () => steps++,
                  onRelease: () => releases++,
                  builder: (context, onLongPress) => IconButton(
                    enableFeedback: false,
                    icon: const Icon(Icons.add),
                    onPressed: () => taps++,
                    onLongPress: onLongPress,
                  ),
                ),
                // A plain tooltip elsewhere in the app must not come up on a
                // long press either.
                IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings),
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect((taps, steps, releases), (1, 0, 0));

    final hold = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.add)),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
    expect(steps, 1);
    await tester.pump(HoldRepeat.every * 5);
    expect(steps, greaterThanOrEqualTo(5));
    expect(find.text('Faster'), findsNothing);
    await hold.up();
    await tester.pump();
    expect(releases, 1);
    final after = steps;
    await tester.pump(HoldRepeat.every * 3);
    expect(steps, after);
    expect(taps, 1);

    await tester.longPress(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Settings'), findsNothing);
    expect(haptics, isEmpty);
    expect(find.bySemanticsLabel('Faster'), findsOneWidget);
  });
}
