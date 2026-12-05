import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/ui/report/report_screen.dart';

/// Produces the App Store / Play listing screenshots.
///
///     flutter drive --driver=test_driver/integration_test.dart \
///       --target=integration_test/screenshot_test.dart -d <device-id>
///
/// Run it on a 6.9" device (iPhone Pro Max) — that is the size Apple asks for.
/// The app is seeded with three weeks of plausible practice first: empty
/// screens sell nothing, and a store listing has to show the app doing its job.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Enough history for the streak, the calendar and the weekly bars to look
  /// like someone actually uses this. Weekends are lighter and two days are
  /// missed on purpose — a perfect grid would look fake.
  Future<void> seed(PracticeRepository repository) async {
    await repository.deleteAll();
    final today = DateTime.now();
    final exercises = exercisesFor(InstrumentFilter.bass);
    // Enough days over the 30-minute goal to show a streak worth having, with
    // one missed day early on so the calendar does not look printed.
    const minutesByDay = [
      35, 40, 0, 45, 30, 25, 50, // three weeks back
      30, 45, 35, 40, 30, 55, 35,
      40, 45, 35, 30, 50, 35, 40,
    ];

    for (var daysAgo = minutesByDay.length - 1; daysAgo >= 0; daysAgo--) {
      final minutes = minutesByDay[minutesByDay.length - 1 - daysAgo];
      if (minutes == 0) continue;
      final day = DateTime(
        today.year,
        today.month,
        today.day - daysAgo,
        19,
        30,
      );
      // Split the day across two exercises so the coverage graph has shape.
      final first = exercises[daysAgo % exercises.length];
      final second = exercises[(daysAgo + 2) % exercises.length];
      await repository.addSession(
        PracticeSession(
          exerciseId: first.id,
          durationSeconds: (minutes * 0.6).round() * 60,
          startedAt: day,
          note: '',
        ),
      );
      await repository.addSession(
        PracticeSession(
          exerciseId: second.id,
          durationSeconds: (minutes * 0.4).round() * 60,
          startedAt: day.add(const Duration(minutes: 40)),
          note: '',
        ),
      );
    }
  }

  testWidgets('capture the store screenshots', (tester) async {
    final repository = SqflitePracticeRepository(DatabaseService());
    await seed(repository);

    final settings = SettingsService();
    // Skip onboarding: the listing should open on the working app.
    await settings.completeOnboarding(
      InstrumentFilter.bass,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 30 * 60,
    );
    await settings.rememberTrialStart(DateTime.now());

    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: repository,
        settings: settings,
        purchases: _ShotBackend(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();

    // Required on iOS before any screenshot can be taken.
    await binding.convertFlutterSurfaceToImage();

    Future<void> shoot(String name) async {
      await tester.pumpAndSettle();
      await binding.takeScreenshot(name);
    }

    Future<void> openTab(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await openTab('Practice');
    await shoot('1-practice');

    await openTab('Report');
    await shoot('2-report');

    await tester.dragUntilVisible(
      find.text('All sessions'),
      find
          .descendant(
            of: find.byType(ReportScreen),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, -240),
    );
    await shoot('3-week');

    await tester.tap(find.text('All sessions'));
    await tester.pumpAndSettle();
    await shoot('4-history');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openTab('Path');
    await shoot('5-path');

    await openTab('Rewards');
    await shoot('6-rewards');
  });
}

/// Screenshots are taken with the app already unlocked; no store involved.
class _ShotBackend implements PurchaseBackend {
  @override
  bool get hasStore => false;

  @override
  Stream<List<PurchaseRecord>> get purchases => const Stream.empty();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [];

  @override
  Future<void> buy(String productId) async {}

  @override
  Future<void> restorePurchases() async {}

  @override
  void dispose() {}
}
