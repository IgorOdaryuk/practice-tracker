import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/backup_transport.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/backup/backup_screen.dart';
import 'package:practice_tracker/viewmodels/exercises_view_model.dart';
import 'package:practice_tracker/viewmodels/plan_view_model.dart';
import 'package:practice_tracker/viewmodels/app_view_model.dart';
import 'package:practice_tracker/viewmodels/backup_view_model.dart';
import 'package:practice_tracker/viewmodels/history_view_model.dart';
import 'package:practice_tracker/viewmodels/report_view_model.dart';
import 'package:practice_tracker/viewmodels/rewards_view_model.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Stands in for the share sheet and the file picker, neither of which exists in
/// a widget test. Records what was handed out and dictates what comes back.
class _FakeTransport implements BackupTransport {
  _FakeTransport({
    this.incoming,
    this.accepted = true,
    this.failure,
    this.hang = false,
  });

  /// True reproduces a native sheet that never answers: iOS sometimes drops
  /// the callback for a Files sheet swiped away.
  final bool hang;

  /// What [receive] returns; null means the user cancelled the picker.
  final String? incoming;

  /// False reproduces a share sheet the user swiped away.
  final bool accepted;

  /// Thrown from [receive] when set.
  final Object? failure;

  String? sentFileName;
  String? sentContents;
  int sends = 0;
  int receives = 0;

  @override
  Future<bool> send({
    required String fileName,
    required String contents,
  }) async {
    sends++;
    sentFileName = fileName;
    sentContents = contents;
    if (hang) return Completer<bool>().future;
    return accepted;
  }

  @override
  Future<String?> receive() async {
    receives++;
    if (failure != null) throw failure!;
    if (hang) return Completer<String?>().future;
    return incoming;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePracticeRepository repository;
  late SettingsService settings;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakePracticeRepository();
    settings = SettingsService();
  });

  Future<void> pumpScreen(WidgetTester tester, _FakeTransport transport) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<PracticeRepository>.value(value: repository),
          ChangeNotifierProvider(create: (_) => AppViewModel(settings)),
          ChangeNotifierProvider(create: (_) => ReportViewModel(repository)),
          ChangeNotifierProvider(
            create: (_) => StreakViewModel(repository, settings),
          ),
          ChangeNotifierProvider(create: (_) => HistoryViewModel(repository)),
          ChangeNotifierProvider(create: (_) => RewardsViewModel(repository)),
          ChangeNotifierProvider(create: (_) => ExercisesViewModel(settings)),
          ChangeNotifierProvider(
            create: (_) => PlanViewModel(repository, settings),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                BackupViewModel(BackupService(repository, settings), transport),
          ),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const BackupScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('backing up hands the transport a named file with the sessions', (
    tester,
  ) async {
    await repository.addSession(
      PracticeSession(
        exerciseId: 'scales',
        durationSeconds: 600,
        startedAt: DateTime(2026, 8, 10, 9),
      ),
    );

    final transport = _FakeTransport();
    await pumpScreen(tester, transport);

    await tester.tap(find.widgetWithText(FilledButton, 'Save a copy'));
    await tester.pumpAndSettle();

    expect(transport.sends, 1);
    expect(transport.sentFileName, endsWith('.json'));
    expect(transport.sentContents, contains('scales'));
    expect(find.textContaining('Backup saved'), findsOneWidget);
  });

  testWidgets('a share sheet the user dismissed is not called a backup', (
    tester,
  ) async {
    // The worst possible lie in this feature: telling someone their history is
    // safe when nothing was written anywhere.
    final transport = _FakeTransport(accepted: false);
    await pumpScreen(tester, transport);

    await tester.tap(find.widgetWithText(FilledButton, 'Save a copy'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Backup saved'), findsNothing);
  });

  testWidgets('restoring reports what came back', (tester) async {
    final file = jsonEncode({
      'app': 'practice_tracker',
      'format': 1,
      'sessions': [
        {
          'exerciseId': 'scales',
          'durationSeconds': 600,
          'startedAt': DateTime(2026, 8, 10, 9).millisecondsSinceEpoch,
        },
      ],
    });

    await pumpScreen(tester, _FakeTransport(incoming: file));

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Choose a file'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Choose a file'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 session restored'), findsOneWidget);
    expect(await repository.getSessions(), hasLength(1));
  });

  testWidgets(
    'a file that is not a backup says so instead of failing quietly',
    (tester) async {
      await pumpScreen(tester, _FakeTransport(incoming: 'a photo, really'));

      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Choose a file'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Choose a file'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining("isn't a Practice Journal backup"),
        findsOneWidget,
      );
    },
  );

  testWidgets('the transport refusing outright still reaches the user', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      _FakeTransport(failure: StateError('picker exploded')),
    );

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Choose a file'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Choose a file'));
    await tester.pumpAndSettle();

    expect(find.textContaining("didn't go through"), findsOneWidget);
  });

  testWidgets('cancelling the picker reports nothing at all', (tester) async {
    await pumpScreen(tester, _FakeTransport());

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Choose a file'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Choose a file'));
    await tester.pumpAndSettle();

    expect(find.textContaining('restored'), findsNothing);
    expect(find.textContaining("didn't go through"), findsNothing);
  });

  testWidgets('a native sheet that never answers leaves both buttons working', (
    tester,
  ) async {
    final transport = _FakeTransport(hang: true);
    await pumpScreen(tester, transport);

    for (var i = 0; i < 7; i++) {
      await tester.tap(find.widgetWithText(FilledButton, 'Save a copy'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(FilledButton, 'Choose a file'));
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(transport.sends, 7);
    expect(transport.receives, 7);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save a copy'),
    );
    final choose = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Choose a file'),
    );
    expect(save.onPressed, isNotNull);
    expect(choose.onPressed, isNotNull);
  });
}
