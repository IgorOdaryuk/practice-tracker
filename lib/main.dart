import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show kIsWeb, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/analytics.dart';
import 'data/backup_service.dart';
import 'data/backup_transport.dart';
import 'data/database_service.dart';
import 'data/metronome_engine.dart';
import 'data/practice_repository.dart';
import 'data/reminder_service.dart';
import 'data/review_prompt.dart';
import 'data/purchase_service.dart';
import 'data/settings_service.dart';
import 'theme/app_theme.dart';
import 'ui/widgets/home_widget_sync.dart';
import 'ui/widgets/top_fade_scroll_behavior.dart';
import 'ui/home_screen.dart';
import 'ui/metronome/metronome_screen.dart';
import 'ui/onboarding/onboarding_flow.dart';
import 'ui/paywall/paywall_view.dart';
import 'ui/widgets/gradient_background.dart';
import 'viewmodels/access_view_model.dart';
import 'viewmodels/app_view_model.dart';
import 'viewmodels/backup_view_model.dart';
import 'viewmodels/exercises_view_model.dart';
import 'viewmodels/history_view_model.dart';
import 'viewmodels/metronome_view_model.dart';
import 'viewmodels/path_view_model.dart';
import 'viewmodels/reminder_view_model.dart';
import 'viewmodels/plan_view_model.dart';
import 'viewmodels/report_view_model.dart';
import 'viewmodels/rewards_view_model.dart';
import 'viewmodels/streak_view_model.dart';
import 'viewmodels/timer_view_model.dart';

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
    yield LicenseEntryWithLineBreaks(const [
      'Space Grotesk',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  final databaseService = DatabaseService();
  final PracticeRepository repository = SqflitePracticeRepository(
    databaseService,
  );
  final settingsService = SettingsService();

  // Only iOS and Android have a store; the macOS build used for development
  // gets a stand-in so it runs with everything open instead of crashing.
  final PurchaseBackend purchases =
      !kIsWeb && (Platform.isIOS || Platform.isAndroid)
      ? StorePurchaseBackend()
      : UnsupportedPurchaseBackend();

  Analytics.track('app_opened', {'cold': true});
  WidgetsBinding.instance.addObserver(_ResumeTracker());

  runApp(
    PracticeTrackerApp(
      repository: repository,
      settings: settingsService,
      purchases: purchases,
    ),
  );
}

/// Counts each return to the foreground as an app open.
class _ResumeTracker with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Analytics.track('app_opened', {'cold': false});
    }
  }
}

/// Stops the click when the app leaves the screen, unless a session is running.
///
/// A tester left the app with the click on and it kept ticking from the
/// background, which reads as a bug. A running session is the exception: then
/// the click is part of the practice and has to survive the screen locking.
class _MetronomeGuard extends StatefulWidget {
  const _MetronomeGuard({required this.child});

  final Widget child;

  @override
  State<_MetronomeGuard> createState() => _MetronomeGuardState();
}

class _MetronomeGuardState extends State<_MetronomeGuard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive too: the app switcher only makes the app inactive (the card is
    // still on screen), and a tester heard the click going on there (26.12).
    // Control Centre and the notification shade stop it as well; that is the
    // owner's call, leaving the screen in any way silences the click.
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.detached) {
      return;
    }
    final metronome = context.read<MetronomeViewModel>();
    // Leaving the app always silences the click, session or not.
    if (!metronome.playing) return;
    metronome.stop();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Stops the click when a page opens over the tabs, except the metronome's own.
///
/// Settings, Backup and the other pushed pages have no metronome control, and
/// a tester was left on Backup mid-session with the click going and nothing
/// to stop it with (26.12). The tabs keep the click and their on/off strip.
class _MetronomePageGuard extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute || previousRoute == null) return;
    if (route.settings.name == MetronomeScreen.routeName) return;
    final context = navigator?.context;
    if (context == null) return;
    final metronome = Provider.of<MetronomeViewModel>(context, listen: false);
    if (metronome.playing) metronome.stop();
  }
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
            reviewPrompt: ReviewPrompt(),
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
        ChangeNotifierProvider(create: (_) => PathViewModel(settings)),
        ChangeNotifierProvider(
          create: (_) => PlanViewModel(repository, settings),
        ),
        ChangeNotifierProvider(
          // Built at launch: it books the week of reminders ahead, and built
          // on first use that only happened once Settings was opened.
          lazy: false,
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
        title: 'Practice Journal',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        scrollBehavior: const TopFadeScrollBehavior(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => _MetronomeGuard(
          child: HomeWidgetSync(
            child: GradientBackground(
              // Still on purpose: a drifting backdrop looked different every
              // time the app came back from the background and read as a bug.
              animate: false,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
        navigatorObservers: [_MetronomePageGuard()],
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
    // "Not now" opens the timer, which is free: without a way past this screen
    // anyone offline, or a reviewer whose sandbox has no products, would be
    // stuck in front of a store that never answers.
    if (access.hasStore &&
        !access.trialStarted &&
        !access.unlocked &&
        !access.offerDismissed) {
      if (access.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return TrackOnShow(
        event: 'paywall_shown',
        props: const {'reason': 'after_onboarding'},
        // A Scaffold gives the text its theme: without one Flutter draws the
        // fallback style, yellow double underlines included, in release too.
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: PaywallView(
            onTrialStarted: () {},
            onNotNow: access.dismissOffer,
          ),
        ),
      );
    }
    return const HomeScreen();
  }
}
