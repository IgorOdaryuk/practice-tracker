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

  Widget app([SettingsService? settings]) => PracticeTrackerApp(
        repository: FakePracticeRepository(),
        settings: settings ?? SettingsService(),
        animateBackground: false,
      );

  /// Sits through the assembling-logo splash that now precedes the funnel.
  Future<void> passSplash(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  /// Drives the funnel up to, but not including, the final "Build my path".
  Future<void> answerEverything(WidgetTester tester) async {
    await passSplash(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bass'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('20 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text("I'm in a quiet place and ready to begin"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm ready 🎯"));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Improve timing / groove'));
    await tester.pumpAndSettle();
  }

  testWidgets('full onboarding builds a roadmap and lands on the Path tab',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Splash → welcome → instrument.
    await passSplash(tester);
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

    // Focus gate: pick the "ready" answer, then proceed.
    await tester.tap(find.text("I'm in a quiet place and ready to begin"));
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
    expect(find.text('Beginner · 0 of 10 stages done'), findsOneWidget);
    expect(find.text('Fretting-hand basics'), findsOneWidget); // F1, current
    expect(find.text('now'), findsOneWidget);
  });

  testWidgets('a failed save says so instead of leaving a dead button',
      (tester) async {
    // Storage does fail in the wild. On the last screen of the funnel that is
    // the worst possible moment: silently swallowing it leaves the user tapping
    // a button that does nothing, with every answer about to be lost.
    final settings = ThrowingSettingsService();
    await tester.pumpWidget(app(settings));
    await tester.pumpAndSettle();

    await answerEverything(tester);
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();

    expect(settings.attempts, 1);
    expect(find.text("Couldn't save your answers — tap to try again."),
        findsOneWidget);
    // Still in the funnel, with the answers intact rather than thrown away.
    expect(find.text('Build my path'), findsOneWidget);
    expect(find.text('Your path'), findsNothing);
  });

  testWidgets('tapping again after a failure really retries', (tester) async {
    // The guard against double-taps must not latch: if it stayed set after a
    // failure, the retry the message invites would be silently ignored and the
    // funnel would be a dead end after all.
    final settings = ThrowingSettingsService();
    await tester.pumpWidget(app(settings));
    await tester.pumpAndSettle();

    await answerEverything(tester);
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();

    settings.failing = false;
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();

    expect(settings.attempts, 2);
    expect(find.text('Your path'), findsOneWidget);
  });
}
