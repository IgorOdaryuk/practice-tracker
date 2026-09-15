import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show kIsWeb, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/backup_service.dart';
import 'data/backup_transport.dart';
import 'data/database_service.dart';
import 'data/metronome_engine.dart';
import 'data/practice_repository.dart';
import 'data/reminder_service.dart';
import 'data/purchase_service.dart';
import 'data/settings_service.dart';
import 'models/practice_session.dart';
import 'theme/app_theme.dart';
import 'ui/home_screen.dart';
import 'ui/onboarding/onboarding_flow.dart';
import 'ui/paywall/paywall_view.dart';
import 'ui/widgets/gradient_background.dart';
import 'viewmodels/access_view_model.dart';
import 'viewmodels/app_view_model.dart';
import 'viewmodels/backup_view_model.dart';
import 'viewmodels/exercises_view_model.dart';
import 'viewmodels/history_view_model.dart';
import 'viewmodels/metronome_view_model.dart';
import 'viewmodels/reminder_view_model.dart';
import 'viewmodels/plan_view_model.dart';
import 'viewmodels/report_view_model.dart';
import 'viewmodels/rewards_view_model.dart';
import 'viewmodels/streak_view_model.dart';
import 'viewmodels/timer_view_model.dart';

/// TEMPORARY (demo): a believable practice week, Mon–Sun of the current week,
/// ~45 minutes a day split over varied bass exercises, some with tempo/notes.
Future<void> _seedDemoWeek(PracticeRepository repository) async {
  const marker = 'demo_week_2026_08_17';
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(marker) ?? false) return;

  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));

  // (day offset, hour, exercise, minutes, tempo, note)
  const plan = [
    (0, 18, 'bass_fingers', 15, null, 'Slow and clean'),
    (0, 18, 'bass_scales', 30, 80, ''),
    (1, 19, 'bass_pluck', 20, null, 'String crossing still rough'),
    (1, 19, 'bass_groove', 25, 92, ''),
    (2, 17, 'bass_scales', 25, 84, 'Minor felt better today'),
    (2, 18, 'bass_arps', 20, null, ''),
    (3, 19, 'bass_groove', 45, 96, 'Locked in with the click'),
    (4, 18, 'bass_fingers', 10, null, ''),
    (4, 18, 'bass_pluck', 35, 100, 'Best run yet'),
    (5, 11, 'bass_arps', 25, null, ''),
    (5, 12, 'bass_scales', 20, 88, ''),
    (6, 11, 'bass_groove', 30, 100, ''),
    (6, 12, 'bass_fingers', 15, null, 'Light day'),
  ];

  for (final (day, hour, exercise, minutes, tempo, note) in plan) {
    await repository.addSession(PracticeSession(
      exerciseId: exercise,
      durationSeconds: minutes * 60,
      startedAt: monday.add(Duration(days: day, hours: hour)),
      tempoBpm: tempo,
      note: note,
    ));
  }
  await prefs.setBool(marker, true);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Desktop builds (macOS/Windows/Linux) have no bundled SQLite, so route
  // sqflite through its FFI factory. Mobile (iOS/Android) uses the platform
  // implementation and skips this entirely.
  if (!kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Space Grotesk ships under the SIL Open Font Licence, which asks for the
  // licence to travel with the font. Registering it here puts it in the
  // "Legal" screen Flutter builds from the licence registry.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Space Grotesk'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });

  final databaseService = DatabaseService();
  final PracticeRepository repository = SqflitePracticeRepository(
    databaseService,
  );
  final settingsService = SettingsService();

  // TEMPORARY (demo, 22.08): seeds one full Mon–Sun week of sessions so the
  // report can be reviewed as a finished product. One-shot via a marker.
  // Remove before any store build.
  unawaited(_seedDemoWeek(repository));

  // Only iOS and Android have a store; the macOS build used for development
  // gets a stand-in so it runs with everything open instead of crashing.
  final PurchaseBackend purchases =
      !kIsWeb && (Platform.isIOS || Platform.isAndroid)
      ? StorePurchaseBackend()
      : UnsupportedPurchaseBackend();

  runApp(
    PracticeTrackerApp(
      repository: repository,
      settings: settingsService,
      purchases: purchases,
    ),
  );
}

class PracticeTrackerApp extends StatelessWidget {
  const PracticeTrackerApp({
    super.key,
    required this.repository,
    required this.settings,
    this.purchases,
    this.backupTransport,
    this.metronome,
    this.reminders,
    this.animateBackground = true,
  });

  final PracticeRepository repository;
  final SettingsService settings;

  /// The store. Tests and the desktop build pass a stand-in; null falls back to
  /// "no store here", which leaves every screen open.
  final PurchaseBackend? purchases;

  /// The share sheet and file picker behind backup. Tests pass a stand-in,
  /// since neither native dialog exists in a widget test.
  final BackupTransport? backupTransport;

  /// The audio engine behind the metronome. Tests pass a silent one — there is
  /// no sound card in a widget test, and starting a real one would leave it
  /// running between cases.
  final MetronomeEngine? metronome;

  /// Books the daily nudge. Tests pass a stand-in, since a widget test has no
  /// notification centre and must not leave real ones scheduled behind it.
  final ReminderScheduler? reminders;

  /// Off in widget tests so the always-on aurora ticker doesn't keep the tree
  /// from settling. Production leaves it on (and it self-disables on the OS
  /// "reduce motion" setting — see [GradientBackground]).
  final bool animateBackground;

  @override
  Widget build(BuildContext context) {
    // One engine, two roles. SoLoud is a singleton, so two objects each
    // initialising it would fight over the same audio device.
    final audio = metronome ?? SoLoudMetronomeEngine();
    return MultiProvider(
      providers: [
        Provider<PracticeRepository>.value(value: repository),
        ChangeNotifierProvider(create: (_) => AppViewModel(settings)),
        ChangeNotifierProvider(
          create: (_) => AccessViewModel(
            purchases ?? UnsupportedPurchaseBackend(),
            settings,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => TimerViewModel(
            repository,
            settings: settings,
            signal: audio,
          ),
        ),
        ChangeNotifierProvider(create: (_) => ReportViewModel(repository)),
        ChangeNotifierProvider(
          create: (_) => StreakViewModel(repository, settings),
        ),
        ChangeNotifierProvider(create: (_) => HistoryViewModel(repository)),
        ChangeNotifierProvider(create: (_) => RewardsViewModel(repository)),
        ChangeNotifierProvider(
          create: (_) => BackupViewModel(
            BackupService(repository, settings),
            backupTransport ?? FileBackupTransport(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => ExercisesViewModel(settings)),
        ChangeNotifierProvider(
          create: (_) => PlanViewModel(repository, settings),
        ),
        ChangeNotifierProvider(
          create: (_) => ReminderViewModel(
            reminders ?? LocalReminderScheduler(),
            settings,
            repository,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => MetronomeViewModel(audio, settings),
        ),
      ],
      child: MaterialApp(
        title: 'Practice Tracker',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => GradientBackground(
          animate: animateBackground,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const _Root(),
      ),
    );
  }
}

/// Chooses the first screen once settings have loaded.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppViewModel>();
    if (app.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (app.error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Couldn't load your settings.",
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.read<AppViewModel>().load(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!app.onboarded) return const OnboardingFlow();

    final access = context.watch<AccessViewModel>();
    // Straight after onboarding, before anything is unlocked, the free period
    // has to be offered explicitly: the guideline wants the terms shown *before*
    // the trial starts, and starting it silently would also hide the price.
    if (access.hasStore && !access.trialStarted && !access.unlocked) {
      if (access.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return PaywallView(onTrialStarted: () {});
    }
    return const HomeScreen();
  }
}
