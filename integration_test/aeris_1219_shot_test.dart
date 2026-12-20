import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/models/day_plan.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/models/instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 19.12 tester notes, on a device: own exercises after a cold start, the
/// press highlight of a plan line, what Add says about the plan, and the ink
/// on the bright blocks.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const own = Exercise(
    id: 'custom_1',
    name: 'Left foot clave',
    instrument: Instrument.drums,
    blurb: '',
  );

  Future<SettingsService> seed({required int trialDaysAgo}) async {
    (await SharedPreferences.getInstance()).clear();
    final settings = SettingsService();
    await settings.completeOnboarding(
      InstrumentFilter.drums,
      years: 3,
      goalId: 'groove',
      dailyGoalSeconds: 60 * 60,
    );
    await settings.rememberTrialStart(
      DateTime.now().subtract(Duration(days: trialDaysAgo)),
    );
    await settings.setCustomExercises(const [own]);
    await settings.setDayPlan(
      DayPlan.empty(DateTime.now())
          .add(exerciseId: 'drums_doubles', minutes: 15, budgetMinutes: 60)!
          .add(exerciseId: own.id, minutes: 10, budgetMinutes: 60)!,
    );
    // As after a cold start: nothing in memory, everything on disk.
    setCustomExercises(const []);
    setRetiredExercises(const []);
    return settings;
  }

  Future<void> open(WidgetTester tester, SettingsService settings) async {
    await tester.pumpWidget(
      PracticeTrackerApp(
        repository: SqflitePracticeRepository(DatabaseService()),
        settings: settings,
        purchases: _Backend(),
        metronome: SilentMetronomeEngine(),
        animateBackground: false,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('aeris 19.12 shots', (tester) async {
    await open(tester, await seed(trialDaysAgo: 2));
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    expect(find.text('Removed exercise'), findsNothing);
    await tester.ensureVisible(find.text(own.name).last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-1-cold-start-plan');

    await tester.tap(find.text(own.name).last);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-2-line-picked');

    // Held down: the highlight has to sit on the outline.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(exerciseById('drums_doubles')!.name).last),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await binding.takeScreenshot('a19-3-line-pressed');
    await gesture.cancel();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add ('));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-4-add-top');
    await tester.scrollUntilVisible(
      find.text('In plan · 10 min'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-5-add-own');
    await tester.tapAt(const Offset(20, 60));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-6-report');
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-7-rewards');
    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-8-path');
  });

  testWidgets('aeris 19.12 paywall shot', (tester) async {
    await open(tester, await seed(trialDaysAgo: 30));
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a19-9-paywall');
  });
}

class _Backend implements PurchaseBackend {
  final _c = StreamController<List<PurchaseRecord>>.broadcast();
  @override
  bool get hasStore => true;
  @override
  Stream<List<PurchaseRecord>> get purchases => _c.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [
    StoreProduct(id: Products.trial, title: '7-day Trial', price: 'Free'),
    StoreProduct(
      id: Products.unlock,
      title: 'Unlock everything',
      price: r'$9.99',
    ),
  ];
  @override
  Future<void> buy(String productId) async {}
  @override
  Future<void> restorePurchases() async {}
  @override
  void dispose() => _c.close();
}
