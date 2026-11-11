import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  // animateBackground:false keeps the always-on aurora ticker from preventing
  // the tree from ever settling.
  Widget app() => PracticeTrackerApp(
    repository: FakePracticeRepository(),
    settings: SettingsService(),
    animateBackground: false,
  );

  testWidgets('boots into the onboarding welcome screen', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('PRACTICE JOURNAL'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('a completed onboarding boots straight into the home shell', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Past onboarding: the welcome pitch is gone.
    expect(find.text('PRACTICE JOURNAL'), findsNothing);
    expect(find.text('Get started'), findsNothing);
  });

  testWidgets('the Report tab renders the streak card and calendar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Switch to the Report tab (any layout overflow would throw here).
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    expect(find.text('day streak'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('CALENDAR'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('CALENDAR'), findsOneWidget);
  });

  testWidgets('history opens from the report and reaches the add form', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    // Into the full session list (empty for a fresh install). The entry card is
    // the last thing on the report, so scroll it into view first.
    final reportList = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('All sessions'),
      400,
      scrollable: reportList,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All sessions'));
    await tester.pumpAndSettle();
    expect(find.text('No sessions yet'), findsOneWidget);

    // Into the manual-entry form (renders every field without overflow).
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    // 'Add session' appears twice (appbar title + submit button).
    expect(find.text('Add session'), findsNWidgets(2));
    expect(find.text('EXERCISE'), findsOneWidget);
    expect(find.text('DURATION'), findsOneWidget);
    expect(find.text('WHEN'), findsOneWidget);
  });
}
