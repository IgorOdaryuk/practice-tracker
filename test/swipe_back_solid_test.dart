import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/widgets/gradient_background.dart';

void main() {
  // Tester, 26.12: swiping Backup away, the page went see-through and the
  // paywall showed through its text. The page must stay solid under the finger.
  testWidgets('a page swiped back slides solid, never see-through', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      backgroundColor: Colors.black,
                      body: Center(child: Text('Second page')),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final home = tester.getCenter(find.text('Second page')).dx;

    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(150, 0));
    await tester.pump();

    // Moved with the finger.
    expect(
      tester.getCenter(find.text('Second page')).dx,
      greaterThan(home + 100),
    );
    // And every fade above the page is at full strength.
    final fades = tester.widgetList<FadeTransition>(
      find.ancestor(
        of: find.text('Second page'),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fades, isNotEmpty);
    for (final fade in fades) {
      expect(fade.opacity.value, 1.0);
    }

    await finger.moveBy(const Offset(120, 0));
    await finger.up();
    await tester.pump();
    // Still solid while it settles off screen.
    await tester.pump(const Duration(milliseconds: 80));
    for (final fade in tester.widgetList<FadeTransition>(
      find.ancestor(
        of: find.text('Second page'),
        matching: find.byType(FadeTransition),
      ),
    )) {
      expect(fade.opacity.value, 1.0);
    }
    await tester.pumpAndSettle();
    expect(find.text('Second page'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  // Tester, 30.12: going back from Backup or Settings the ground got lighter.
  // The page beneath was darkened by a shadow of its own during the swipe.
  testWidgets('the page beneath keeps its colour during a swipe back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final shot = GlobalKey();
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          navigatorKey: nav,
          theme: buildAppTheme(),
          builder: (_, child) => GradientBackground(child: child!),
          home: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<List<int>> ground() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (final y in [40, 300, 600, 820])
            for (var c = 0; c < 3; c++) data.getUint8((y * 390 + 20) * 4 + c),
        ];
      }))!;
    }

    final home = await ground();
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const GradientBackground(
          child: Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(220, 0));
    await tester.pump();
    expect(await ground(), home);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(await ground(), home);
    await tester.pumpAndSettle();
    expect(await ground(), home);
  });
}
