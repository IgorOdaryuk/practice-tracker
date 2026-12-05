import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/ui/path/your_path_screen.dart';

/// Lesson links are typed in by hand into the roadmap data. A malformed one
/// used to reach `Uri.parse` unguarded, and an unopenable scheme reached
/// `launchUrl` unguarded — either way a tap on "Watch lesson" threw instead of
/// saying it could not open. Plugins are unavailable in a widget test, so the
/// launch fails here too, which is exactly the path being checked.
///
/// Only the malformed-link path is covered: in a widget test `launchUrl` neither
/// throws nor reports failure, so the unopenable-scheme branch cannot be driven
/// from here.
void main() {
  Future<void> pumpStage(WidgetTester tester, String url) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WatchButton(url: url)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a broken link says so instead of throwing', (tester) async {
    await pumpStage(tester, 'http://[');

    await tester.tap(find.text('Watch lesson'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("Couldn't open the video"), findsOneWidget);
  });
}
