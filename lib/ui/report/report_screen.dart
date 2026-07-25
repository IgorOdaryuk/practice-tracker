import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/app_view_model.dart';
import '../../models/instrument.dart';
import '../../viewmodels/history_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../history/history_screen.dart';
import '../widgets/beats_pill.dart';
import '../widgets/weekly_report.dart';
import 'month_calendar.dart';
import 'streak_card.dart';

/// Report tab: this week's coverage graph + a paywall teaser for past weeks.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = context.watch<AppViewModel>().filter;
    final report = context.watch<ReportViewModel>();
    final streak = context.read<StreakViewModel>();
    final exercises = exercisesFor(filter);
    final practiced =
        exercises.where((e) => report.secondsFor(e.id) > 0).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('This week'),
        actions: const [BeatsPill()],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([report.load(), streak.load()]),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            const StreakCard(),
            const SizedBox(height: 28),
            Text(
              'CALENDAR',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.violet,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Every day you hit your goal, filled in.',
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
            ),
            const SizedBox(height: 16),
            const MonthCalendar(),
            const SizedBox(height: 28),
            _SummaryCard(
              total: report.total,
              sessions: report.sessionCount,
              practiced: practiced,
              totalExercises: exercises.length,
            ),
            const SizedBox(height: 24),
            Text(
              'COVERAGE',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.violet,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'What you played vs. the gaps you skipped.',
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
            ),
            const SizedBox(height: 16),
            WeeklyReport(filter: filter),
            const SizedBox(height: 28),
            _HistoryEntryCard(filter: filter),
            const SizedBox(height: 28),
            const _LockedWeeksCard(),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.total,
    required this.sessions,
    required this.practiced,
    required this.totalExercises,
  });

  final Duration total;
  final int sessions;
  final int practiced;
  final int totalExercises;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          children: [
            _Stat(value: total.compact, label: 'practiced'),
            _divider(),
            _Stat(value: '$sessions', label: 'sessions'),
            _divider(),
            _Stat(value: '$practiced/$totalExercises', label: 'exercises'),
          ],
        ),
      ),
    );
  }

  Widget _divider() =>
      Container(width: 1, height: 36, color: AppColors.cardBorder);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
          ),
        ],
      ),
    );
  }
}

/// Tappable entry to the full session list. Reloads the report + streak on
/// return, so edits made in history (delete, back-date, retime) show up here.
class _HistoryEntryCard extends StatelessWidget {
  const _HistoryEntryCard({required this.filter});

  final InstrumentFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = context.watch<HistoryViewModel>().sessions.length;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () async {
        final report = context.read<ReportViewModel>();
        final streak = context.read<StreakViewModel>();
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HistoryScreen(filter: filter),
          ),
        );
        await Future.wait([report.load(), streak.load()]);
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            const Icon(Icons.history, color: AppColors.violet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'All sessions',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    count == 0
                        ? 'Log one you did off-app'
                        : '$count logged · tap to edit or add',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.white60),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}

class _LockedWeeksCard extends StatelessWidget {
  const _LockedWeeksCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              const Icon(Icons.lock_outline, color: AppColors.violet),
              const SizedBox(width: 10),
              Text(
                'Unlock all weeks',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'The free plan tracks the current week with every feature. Upgrade '
            'to keep your full history and watch progress build week over week.',
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: null,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Upgrade (coming soon)'),
          ),
        ],
      ),
    );
  }
}
