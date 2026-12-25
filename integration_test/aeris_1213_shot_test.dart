import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/backup_service.dart';
import 'package:practice_tracker/data/backup_transport.dart';
import 'package:practice_tracker/data/database_service.dart';
import 'package:practice_tracker/data/practice_repository.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/theme/app_theme.dart';
import 'package:practice_tracker/ui/backup/backup_screen.dart';
import 'package:practice_tracker/viewmodels/app_view_model.dart';
import 'package:practice_tracker/viewmodels/backup_view_model.dart';
import 'package:practice_tracker/viewmodels/history_view_model.dart';
import 'package:practice_tracker/viewmodels/report_view_model.dart';
import 'package:practice_tracker/viewmodels/rewards_view_model.dart';
import 'package:practice_tracker/viewmodels/streak_view_model.dart';
import 'package:provider/provider.dart';

class _NoTransport implements BackupTransport {
  @override
  Future<bool> send({required String fileName, required String contents}) async => false;
  @override
  Future<String?> receive() async => null;
}

/// 13.12 tester note: Restore from a file looked switched off next to the lime Back up now.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('aeris 13.12 backup shot', (tester) async {
    final repository = SqflitePracticeRepository(DatabaseService());
    final settings = SettingsService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<PracticeRepository>.value(value: repository),
          ChangeNotifierProvider(create: (_) => AppViewModel(settings)),
          ChangeNotifierProvider(create: (_) => ReportViewModel(repository)),
          ChangeNotifierProvider(create: (_) => StreakViewModel(repository, settings)),
          ChangeNotifierProvider(create: (_) => HistoryViewModel(repository)),
          ChangeNotifierProvider(create: (_) => RewardsViewModel(repository)),
          ChangeNotifierProvider(
            create: (_) => BackupViewModel(BackupService(repository, settings), _NoTransport()),
          ),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const BackupScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('a13-backup');
  });
}
