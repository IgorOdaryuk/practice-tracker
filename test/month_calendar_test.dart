import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/report/month_calendar.dart';
import 'package:practice_tracker/viewmodels/history_view_model.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// A shade answers "how did I do". Only a number and the sessions behind it
/// answer "what happened" — which is what the day sheet is for.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePracticeRepository repository;
  late SettingsService settings;

  // Mid-month so there are days either side of it inside the same grid.
  final today = DateTime(2026, 8, 16);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakePracticeRepository();
    settings = SettingsService();
  });

  Future<void> pump(WidgetTester tester) async {
    final streak = StreakViewModel(repository, settings, now: () => today);
    final history = HistoryViewModel(repository);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: streak),
          ChangeNotifierProvider.value(value: history),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(child: MonthCalendar()),
          ),
        ),
      ),
    );
    await streak.load();
    await history.load();
    await tester.pumpAndSettle();
  }

  testWidgets('a day opens with its share of the goal and what was played', (
    tester,
  ) async {
    await settings.setDailyGoalSeconds(20 * 60);
    await repository.addSession(
      PracticeSession(
        exerciseId: 'scales',
        durationSeconds: 14 * 60,
        startedAt: DateTime(2026, 8, 14, 19, 0),
      ),
    );

    await pump(tester);
    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();

    expect(find.text('August 14'), findsOneWidget);
    // 14 of 20 minutes: the number is the point — it is what prompts "why did
    // I not get there?".
    expect(find.textContaining('70%'), findsOneWidget);
  });

  testWidgets('several sessions in a day are all listed', (tester) async {
    await settings.setDailyGoalSeconds(20 * 60);
    for (final minutes in [8, 12]) {
      await repository.addSession(
        PracticeSession(
          exerciseId: 'scales',
          durationSeconds: minutes * 60,
          startedAt: DateTime(2026, 8, 14, 10 + minutes, 0),
        ),
      );
    }

    await pump(tester);
    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();

    expect(find.text('8m 00s'), findsOneWidget);
    expect(find.text('12m 00s'), findsOneWidget);
    // 20 of 20 — the day is met, and the sheet says so rather than rounding
    // past it.
    expect(find.textContaining('100%'), findsOneWidget);
  });

  testWidgets('an empty day says so instead of showing nothing', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing logged'), findsOneWidget);
  });

  testWidgets('a day that has not happened yet does not open', (tester) async {
    // There is nothing to explain about tomorrow.
    await pump(tester);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();

    expect(find.text('August 20'), findsNothing);
  });
}
