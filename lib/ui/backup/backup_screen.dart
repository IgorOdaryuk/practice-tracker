import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/exercises_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/backup_view_model.dart';
import '../../viewmodels/history_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import '../../viewmodels/rewards_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../widgets/design_kit.dart';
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
    final exercises = context.read<ExercisesViewModel>();
    final plan = context.read<PlanViewModel>();
    await Future.wait([
      app.load(),
      report.load(),
      streak.load(),
      history.load(),
      rewards.load(),
      exercises.load(),
      plan.refresh(),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Headline('Keep a copy\nof your practice', size: 38),
                const SizedBox(height: 14),
                Text(
                  "Your practice is saved only on this phone\nThere's no account or cloud sync, so if you lose your phone, you lose your history. Keep a backup",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textDim,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                _Action(
                  color: AppColors.lime,
                  icon: Icons.ios_share,
                  title: 'Back up now',
                  body:
                      'Saves one file with every session and your settings\nPut '
                      'it in Files, a cloud drive, or send it to yourself',
                  buttonLabel: 'Save a copy',
                  busy: backup.busy,
                  onPressed: () => context.read<BackupViewModel>().export(),
                ),
                const SizedBox(height: 10),
                // A bright block like Back up now, in its own colour: the grey glass card
                // looked switched off next to the lime one (aeris 13.12).
                _Action(
                  color: AppColors.sky,
                  icon: Icons.settings_backup_restore,
                  title: 'Restore from a file',
                  body:
                      "Adds back anything that's missing\nNothing already here is changed or doubled",
                  buttonLabel: 'Choose a file',
                  busy: backup.busy,
                  onPressed: () async {
                    final changed = await context
                        .read<BackupViewModel>()
                        .import();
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
                  'The backup has your sessions and settings, but not your purchase\nAlready bought Pro? Tap Restore purchases on the unlock screen',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textDim,
                    height: 1.4,
                  ),
                ),
              ],
            ),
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
    this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final String buttonLabel;
  final bool busy;
  final VoidCallback onPressed;
  final bool filled;

  /// A colour block when set, glass otherwise.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final block = color;
    final ink = block == null ? Colors.white : AppColors.inkOn(block);
    final button = filled
        ? FilledButton(
            onPressed: busy ? null : onPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: block == null ? null : AppColors.navyDeep,
            ),
            child: Text(buttonLabel),
          )
        : OutlinedButton(
            onPressed: busy ? null : onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(buttonLabel),
          );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 24,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: ink,
                ),
              ),
            ),
            Icon(icon, color: block == null ? AppColors.violet : ink),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            height: 1.4,
            color: block == null
                ? AppColors.textDim
                : ink.withValues(alpha: 0.78),
          ),
        ),
        const SizedBox(height: 16),
        button,
      ],
    );
    return block == null
        ? GlassCard(child: content)
        : ColorBlock(color: block, child: content);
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
        borderRadius: BorderRadius.circular(22),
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
