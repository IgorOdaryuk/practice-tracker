import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../models/instrument.dart';
import '../../models/practice_session.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_format.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/history_view_model.dart';
import '../widgets/gradient_background.dart';
import '../widgets/glass.dart';
import '../widgets/design_kit.dart';
import '../widgets/exercise_visuals.dart';
import 'session_editor_screen.dart';
import '../widgets/exercise_names.dart';

/// Full list of logged sessions: tap to edit, swipe to delete, + to add one you
/// did off-app. [filter] scopes the exercise picker in the editor.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.filter});

  final InstrumentFilter filter;

  Future<void> _openEditor(
    BuildContext context, {
    PracticeSession? existing,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SessionEditorScreen(filter: filter, existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    watchExerciseNames(context);
    final history = context.watch<HistoryViewModel>();

    // Own opaque backdrop so this pushed route covers the screen behind it during
    // the navigation transition (transparent scaffolds otherwise overlap).
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('History'),
          actions: [
            GlassIconButton(
              onPressed: () => _openEditor(context),
              icon: Icons.add,
              tooltip: 'Add session',
            ),
          ],
        ),
        body: _body(context, history),
      ),
    );
  }

  Widget _body(BuildContext context, HistoryViewModel history) {
    if (history.loading && history.sessions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (history.error != null) {
      return _ErrorState(onRetry: () => history.load());
    }
    if (history.isEmpty) {
      return const _EmptyState();
    }
    final total = history.sessions.fold<int>(
      0,
      (sum, s) => sum + s.durationSeconds,
    );
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      itemCount: history.sessions.length + 1,
      separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 18 : 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Row(
            children: [
              Expanded(
                child: KpiTile(
                  label: 'Sessions logged',
                  value: '${history.sessions.length}',
                  color: AppColors.lime,
                  icon: Icons.history,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KpiTile.time(
                  label: 'Time logged',
                  time: Duration(seconds: total),
                  color: AppColors.violetDeep,
                  icon: Icons.timer_outlined,
                ),
              ),
            ],
          );
        }
        final i = index - 1;
        final session = history.sessions[i];
        return _SessionTile(
          session: session,
          onTap: () => _openEditor(context, existing: session),
          onDelete: () => history.delete(session.id!),
        );
      },
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.onTap,
    required this.onDelete,
  });

  final PracticeSession session;
  final VoidCallback onTap;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = exerciseName(session.exerciseId);
    final when = session.startedAt;

    return Dismissible(
      key: ValueKey(session.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.gap.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(22),
        ),
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete this session?'),
            content: Text('$name · ${friendlyDay(when)}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.gap),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirmed != true) return false;
        try {
          await onDelete();
          return true;
        } catch (_) {
          // Keep the row: letting it slide away while the record survives in the
          // database means the session reappears on the next open, with nothing
          // to explain why.
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Couldn't delete\nTry again")),
            );
          }
          return false;
        }
      },
      child: GlassCard(
        radius: 22,
        padding: EdgeInsets.zero,
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          contentPadding: const EdgeInsets.fromLTRB(14, 6, 18, 6),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              iconForExercise(session.exerciseId),
              color: AppColors.violet,
              size: 22,
            ),
          ),
          title: Text(
            name,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          subtitle: Text(
            session.note.isNotEmpty
                ? '${friendlyDay(when)} · ${hhmm(when)} · ${session.note}'
                : '${friendlyDay(when)} · ${hhmm(when)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textDim,
            ),
          ),
          trailing: Text(
            session.duration.compact,
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppColors.violet,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 48, color: Colors.white38),
            const SizedBox(height: 16),
            Text(
              'No sessions yet',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Practiced without the app? Tap + to add it\nIt still counts toward your streak',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Couldn't load your history",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
