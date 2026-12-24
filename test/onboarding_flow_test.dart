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
  Future<void> answerEverything(WidgetTester tester, {int minutes = 20}) async {
    await passSplash(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bass'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('$minutes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text("I'm in a quiet place and ready to begin"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm ready"));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Improve timing / groove'));
    await tester.pumpAndSettle();
  }

  // A fresh install showed "0 of 20 min today" whatever goal was picked: the
  // streak and the plan were built at launch, before the answer existed, and
  // kept the default until the app was restarted.
  for (final minutes in [30, 10]) {
    testWidgets('the daily goal picked in onboarding shows on first launch '
        '($minutes min)', (tester) async {
      // A phone, so every goal chip is on screen (the default 800×600 test
      // window cuts off the second row).
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      await answerEverything(tester, minutes: minutes);
      await tester.tap(find.text('Build my path'));
      await tester.pumpAndSettle();

      expect(find.text('0 of $minutes min today'), findsOneWidget);
      expect(find.text('$minutes min open'), findsOneWidget);
      expect(find.text('0 of 20 min today'), findsNothing);
    });
  }

  testWidgets('full onboarding builds a roadmap shown on the Path tab', (
    tester,
  ) async {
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
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Focus gate: pick the "ready" answer, then proceed.
    await tester.tap(find.text("I'm in a quiet place and ready to begin"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm ready"));
    await tester.pumpAndSettle();

    // Years: default 1 year → Continue.
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Goal: groove.
    await tester.tap(find.text('Improve timing / groove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();

    // Lands on the timer (the tab that is free forever); the roadmap built
    // for a beginner (1 year) is one tab away: Fundamentals first, goal shown.
    expect(find.text('Ready when you are'), findsOneWidget);
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(find.text('Your path'), findsOneWidget);
    expect(find.text('Improve timing / groove'), findsOneWidget);
    expect(find.text('Beginner · 0 of 10 stages done'), findsOneWidget);
    expect(find.text('Fretting-hand basics'), findsOneWidget); // F1, current
    expect(find.text('now'), findsOneWidget);
  });

  testWidgets('a failed save says so instead of leaving a dead button', (
    tester,
  ) async {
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
    expect(
      find.text("Couldn't save your answers, tap to try again"),
      findsOneWidget,
    );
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
    // Out of the funnel and onto the timer.
    expect(find.text('Build my path'), findsNothing);
    expect(find.text('Ready when you are'), findsOneWidget);
  });

  testWidgets('a tap skips the splash', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('drums skip the bass goals and get no bass roadmap', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await passSplash(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Drums'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Back and forth keeps the answer: Continue is live straight away.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(
      find.text('How much time can you dedicate to practice each day?'),
      findsOneWidget,
    );

    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm not ready to practice right now"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue anyway'));
    await tester.pumpAndSettle();

    // Years is the last question: no bass goals follow.
    await tester.tap(find.text('Start practicing'));
    await tester.pumpAndSettle();
    expect(find.text('Improve timing / groove'), findsNothing);
    expect(find.text('Ready when you are'), findsOneWidget);

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(find.text('The roadmap is written for bass'), findsOneWidget);
    expect(find.text('Fretting-hand basics'), findsNothing);
  });

  testWidgets('the instrument picker offers six instruments', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await passSplash(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    for (final label in [
      'Guitar',
      'Bass',
      'Drums',
      'Piano',
      'Vocals',
      'Other instrument',
    ]) {
      expect(
        find.text(label, skipOffstage: false),
        findsOneWidget,
        reason: label,
      );
    }
    expect(
      find.text(
        'Violin, sax, cello, flute or anything else',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('other instrument finishes onboarding with no bass roadmap', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await passSplash(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Other instrument'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other instrument'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm in a quiet place and ready to begin"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm ready"));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start practicing'));
    await tester.pumpAndSettle();
    expect(find.text('Improve timing / groove'), findsNothing);
    expect(find.text('Ready when you are'), findsOneWidget);

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(find.text('The roadmap is written for bass'), findsOneWidget);
  });
}
