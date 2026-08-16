import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/backup_view_model.dart';
import '../../viewmodels/history_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import '../../viewmodels/rewards_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../widgets/gradient_background.dart';

/// Take your practice off this phone, and bring it back onto another one.
///
/// Reachable from the report and from the paywall — the second on purpose: a
/// user whose free period has ended can no longer see their history, and the
/// one thing they must never lose along with the view of it is the data itself.
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  /// The screens that show sessions all cache their own copy, so a restore has
  /// to tell them to look again — otherwise the report still shows the numbers
  /// from before the import until the app is restarted.
  Future<void> _reloadEverything(BuildContext context) async {
    final app = context.read<AppViewModel>();
    final report = context.read<ReportViewModel>();
    final streak = context.read<StreakViewModel>();
    final history = context.read<HistoryViewModel>();
    final rewards = context.read<RewardsViewModel>();
    await Future.wait([
      app.load(),
      report.load(),
      streak.load(),
      history.load(),
      rewards.load(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backup = context.watch<BackupViewModel>();

    // Own opaque backdrop so this pushed route covers the screen behind it
    // during the navigation transition.
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Backup')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Text(
                'Your practice lives on this phone and nowhere else. No account, '
                'no server, nothing sent anywhere — which also means a lost '
                'phone is a lost history unless you keep a copy.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 28),
              _Action(
                icon: Icons.ios_share,
                title: 'Back up now',
                body: 'Saves one file with every session and your settings. Put '
                    'it in Files, a cloud drive, or send it to yourself.',
                buttonLabel: 'Save a copy',
                busy: backup.busy,
                onPressed: () => context.read<BackupViewModel>().export(),
              ),
              const SizedBox(height: 20),
              _Action(
                icon: Icons.settings_backup_restore,
                title: 'Restore from a file',
                body: 'Adds back anything missing. Sessions already here are '
                    'left alone, so restoring twice changes nothing.',
                buttonLabel: 'Choose a file',
                busy: backup.busy,
                filled: false,
                onPressed: () async {
                  final changed =
                      await context.read<BackupViewModel>().import();
                  if (changed && context.mounted) {
                    await _reloadEverything(context);
                  }
                },
              ),
              if (backup.message != null) ...[
                const SizedBox(height: 24),
                _Outcome(message: backup.message!, failed: backup.failed),
              ],
              const SizedBox(height: 24),
              Text(
                'The file holds your sessions and your answers — never your '
                'purchase. Bought the app already? Restore purchases on the '
                'unlock screen brings that back.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.white38, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.busy,
    required this.onPressed,
    this.filled = true,
  });

  final IconData icon;
  final String title;
  final String body;
  final String buttonLabel;
  final bool busy;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = filled
        ? FilledButton(
            onPressed: busy ? null : onPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(buttonLabel),
          )
        : OutlinedButton(
            onPressed: busy ? null : onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(buttonLabel),
          );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.violet),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: Colors.white60, height: 1.35),
          ),
          const SizedBox(height: 16),
          button,
        ],
      ),
    );
  }
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.message, required this.failed});

  final String message;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = failed ? AppColors.gap : AppColors.violet;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colour.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            failed ? Icons.error_outline : Icons.check_circle_outline,
            color: colour,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
