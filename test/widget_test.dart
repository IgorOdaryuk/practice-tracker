import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Don't hit the network for fonts during tests.
    GoogleFonts.config.allowRuntimeFetching = false;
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

    expect(find.text('PRACTICE TRACKER'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('a completed onboarding boots straight into the home shell',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Past onboarding: the welcome pitch is gone.
    expect(find.text('PRACTICE TRACKER'), findsNothing);
    expect(find.text('Get started'), findsNothing);
  });

  testWidgets('the Report tab renders the streak card and calendar',
      (tester) async {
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
    expect(find.text('CALENDAR'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('history opens from the report and reaches the add form',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
      'instrument_filter': 'bass',
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    // Into the full session list (empty for a fresh install). Scroll to the
    // bottom-most card first so the entry card clears the navigation bar.
    final reportList = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Unlock all weeks'),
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
