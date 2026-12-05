import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/reminder_service.dart';
import 'dart:async';

import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/purchase_service.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/main.dart';
import 'package:practice_tracker/ui/report/report_screen.dart';

/// End-to-end walk over every screen, run on a real device or simulator:
///
///     flutter test integration_test -d <device-id>
///
/// Widget tests run at a fixed 800x600 logical canvas, so they cannot see what
/// a real phone screen does to the layout. This walk drives the app at the
/// device's true size and orientation — any RenderFlex overflow, unbounded
/// constraint, or runtime exception on the way fails the test.
///
/// The real repository and settings are used on purpose: this also exercises
/// sqflite and shared_preferences through their platform channels, which unit
/// tests replace with fakes.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// The app under test, with two substitutions.
  ///
  /// The aurora background animates forever and `pumpAndSettle` waits for an
  /// idle frame, so it is switched off exactly as in the widget tests. The store
  /// is stubbed because the real StoreKit sandbox only answers when Xcode
  /// launches the app with a StoreKit configuration attached, which a
  /// `flutter test` run does not do — the paywall and the gate are still
  /// exercised for real.
  /// [textScale] mimics the system font-size slider. People with poor eyesight
  /// live at 2.0, and it is the cheapest way there is to burst a layout that
  /// looks fine at the default.
  Widget app({double textScale = 1.0}) {
    final base = PracticeTrackerApp(
      repository: SqflitePracticeRepository(DatabaseService()),
      settings: SettingsService(),
      purchases: _WalkPurchaseBackend(),
      // Silent on purpose: the walk opens the metronome to check its layout,
      // and a real engine would leave a click running through the rest of the
      // run — and through whatever the machine is doing afterwards.
      metronome: SilentMetronomeEngine(),
      // Also silent: a walk must not leave real notifications booked on the
      // machine it ran on, and the permission prompt would block the run.
      reminders: SilentReminderScheduler(),
      animateBackground: false,
    );
    if (textScale == 1.0) return base;
    return MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: base,
    );
  }

  /// Onboarding only appears on a fresh install. On a device that already ran
  /// the app it is skipped, so the walk stays re-runnable.
  Future<void> completeOnboardingIfShown(WidgetTester tester) async {
    if (find.text('Get started').evaluate().isEmpty) return;

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bass'));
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

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Improve timing / groove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build my path'));
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('every screen renders on this device without overflow', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await completeOnboardingIfShown(tester);

    // The free period has to be offered before anything opens up.
    expect(find.text('Your first 7 days'), findsOneWidget);
    await tester.tap(find.text('Start my 7 days'));
    await tester.pumpAndSettle();

    // Path — the roadmap tiles are the tallest content in the app.
    await openTab(tester, 'Path');
    expect(find.text('Your path'), findsOneWidget);

    // Practice — the plan sits above the timer while idle.
    await openTab(tester, 'Practice');
    expect(find.text("Today's plan"), findsOneWidget);
    await tester.tap(find.textContaining('min left'));
    await tester.pumpAndSettle();
    expect(find.text('Add to today'), findsOneWidget);
    await tester.tap(find.text('Scales').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add to plan'));
    await tester.pumpAndSettle();

    // Run the timer for real, then stop and discard.
    expect(find.textContaining('Start'), findsOneWidget);
    // With a plan above it the button sits below the fold on a phone.
    await tester.ensureVisible(find.textContaining('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Start'));
    await tester.pump(const Duration(seconds: 2));
    await tester.ensureVisible(find.text('Stop'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();

    // The stop nudge, then the review state with its note field.
    expect(find.text('Stopping already?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Save session'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    // Report — streak card, month calendar, weekly bars.
    await openTab(tester, 'Report');
    await tester.pumpAndSettle();

    // History and the manual-entry form, reached from the report. On a real
    // phone this card sits below the fold, so it has to be scrolled to first —
    // the 800x600 widget-test canvas showed it without any scrolling.
    //
    // The scrollable has to be named explicitly: [IndexedStack] keeps every tab
    // alive, so a bare `find.byType(Scrollable)` matches several at once.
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
    await tester.pumpAndSettle();
    await tester.tap(find.text('All sessions'));
    await tester.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Backup, the card below history. Only rendered, never tapped through: both
    // buttons hand off to a native share sheet or file picker, which no test can
    // drive and which would hang the run waiting for a human.
    await tester.dragUntilVisible(
      find.text('Backup'),
      find
          .descendant(
            of: find.byType(ReportScreen),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Backup'));
    await tester.pumpAndSettle();
    expect(find.text('Save a copy'), findsOneWidget);
    expect(find.text('Choose a file'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Metronome, reached from the timer's app bar. Started and stopped for
    // real — the engine is silent here, but everything up to it runs.
    await openTab(tester, 'Practice');
    await tester.ensureVisible(find.byIcon(Icons.graphic_eq));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.graphic_eq));
    await tester.pumpAndSettle();
    expect(find.text('BPM'), findsOneWidget);
    await tester.tap(find.text('+5'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Start'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Stop'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Stop'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Settings, the other entry in the timer's app bar: the reminder switch and
    // the daily goal, both of which have to stay reachable when the report is
    // locked.
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Remind me to practice'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Time'), findsOneWidget);
    await tester.tap(find.text('45 min'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Rewards — the last tab.
    await openTab(tester, 'Rewards');
    await tester.pumpAndSettle();
  });

  testWidgets('every tab survives the system font at 200%', (tester) async {
    // Accessibility text sizes are where fixed-height rows and side-by-side
    // stats break first, and nothing in the widget-test suite runs at anything
    // other than the default scale. Onboarding is already done by the walk
    // above, so this starts on the home shell.
    await tester.pumpWidget(app(textScale: 2.0));
    await tester.pumpAndSettle();

    for (final tab in ['Path', 'Practice', 'Report', 'Rewards']) {
      await openTab(tester, tab);
      await tester.pumpAndSettle();
    }
  });
}

/// Minimal store for the walk: buying just reports the purchase back, which is
/// all the entitlement rules need.
class _WalkPurchaseBackend implements PurchaseBackend {
  final _controller = StreamController<List<PurchaseRecord>>.broadcast();

  @override
  bool get hasStore => true;

  @override
  Stream<List<PurchaseRecord>> get purchases => _controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> loadProducts(Set<String> ids) async => const [
    StoreProduct(id: Products.trial, title: '7-day Trial', price: 'Free'),
    StoreProduct(id: Products.unlock, title: 'Unlock', price: r'$9.99'),
  ];

  @override
  Future<void> buy(String productId) async {
    _controller.add([PurchaseRecord(productId: productId, purchasedAt: null)]);
  }

  @override
  Future<void> restorePurchases() async {}

  @override
  void dispose() => _controller.close();
}
