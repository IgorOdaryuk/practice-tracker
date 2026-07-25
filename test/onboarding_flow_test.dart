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
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget app() => PracticeTrackerApp(
        repository: FakePracticeRepository(),
        settings: SettingsService(),
        animateBackground: false,
      );

  testWidgets('full onboarding builds a roadmap and lands on the Path tab',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Welcome → instrument.
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // Instrument: Bass.
    await tester.tap(find.text('Bass'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Daily time: 20 min.
    await tester.tap(find.text('20 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Focus gate: check both, then proceed.
    await tester.tap(find.text('My phone is on silent'));
    await tester.tap(find.text("I'm somewhere I won't be interrupted"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm ready 🎯"));
    await tester.pumpAndSettle();

    // Years: default 1 year → Continue.
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Goal: groove.
    await tester.tap(find.text('Improve timing / groove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();

    // Lands on the Path tab with the roadmap built for a beginner (1 year):
    // Fundamentals first, and the goal title shown.
    expect(find.text('Your path'), findsOneWidget);
    expect(find.text('Improve timing / groove'), findsOneWidget);
    expect(find.text('Beginner · 10 stages'), findsOneWidget);
    expect(find.text('Fretting-hand basics'), findsOneWidget); // F1, current
    expect(find.text('now'), findsOneWidget);
  });
}
