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
import '../backup/backup_screen.dart';
import '../history/history_screen.dart';
import '../widgets/trial_notice.dart';
import '../widgets/beats_pill.dart';
import '../widgets/weekly_report.dart';
import '../widgets/design_kit.dart';
import 'month_calendar.dart';
import 'streak_card.dart';

/// Report tab: the streak, the month calendar, this week's coverage graph, and
/// the ways into the full session history and into backup. This whole tab is
/// what the purchase buys, so the shell swaps it for the paywall once the free
/// period ends — nothing here needs to tease a lock of its own.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = context.watch<AppViewModel>().filter;
    final report = context.watch<ReportViewModel>();
    final streak = context.read<StreakViewModel>();
    final exercises = exercisesFor(filter);
    final practiced = exercises
        .where((e) => report.secondsFor(e.id) > 0)
        .length;

    final streakData = context.watch<StreakViewModel>();
    final gaps = exercises.length - practiced;

    return Scaffold(
      appBar: AppBar(
        // Named like its tab: streak and month calendar sit above the week, so
        // 'This week' undersold it.
        title: const Text('Report'),
        actions: const [BeatsPill()],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([report.load(), streak.load()]),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            const TrialNotice(),
            const StreakCard(),
            const SizedBox(height: 12),
            // This week in four numbers, two by two.
            Row(
              children: [
                Expanded(
                  child: KpiTile(
                    label: 'Practiced',
                    value: report.total.compact,
                    color: AppColors.violetDeep,
                    icon: Icons.timer_outlined,
                    pill: const Pill(label: 'this week', dense: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KpiTile(
                    label: 'Sessions',
                    value: '${report.sessionCount}',
                    color: AppColors.sky,
                    icon: Icons.play_arrow_rounded,
                    pill: const Pill(
                      label: 'this week',
                      color: AppColors.sky,
                      dense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: KpiTile(
                    label: 'Exercises',
                    value: '$practiced/${exercises.length}',
                    color: AppColors.lime,
                    icon: Icons.grid_view_rounded,
                    pill: Pill(
                      label: gaps == 0
                          ? 'no gaps'
                          : '$gaps ${gaps == 1 ? 'gap' : 'gaps'}',
                      color: gaps == 0 ? AppColors.lime : AppColors.gap,
                      dense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KpiTile(
                    label: 'Best streak',
                    value: '${streakData.longestStreak}',
                    unit: streakData.longestStreak == 1 ? 'day' : 'days',
                    color: AppColors.coral,
                    icon: Icons.local_fire_department_outlined,
                    pill: const Pill(
                      label: 'all time',
                      color: AppColors.coral,
                      dense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _TrendCard(),
            const SizedBox(height: 28),
            Text(
              'CALENDAR',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Filled means the goal was met\n'
              'Outlined means you played, short of it',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textDim,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            const GlassCard(
              padding: EdgeInsets.fromLTRB(14, 16, 14, 14),
              child: MonthCalendar(),
            ),
            const SizedBox(height: 28),
            Text(
              'COVERAGE',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'What you played this week vs the gaps you skipped',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: WeeklyReport(filter: filter),
            ),
            const SizedBox(height: 28),
            _HistoryEntryCard(filter: filter),
            const SizedBox(height: 10),
            const _BackupEntryCard(),
          ],
        ),
      ),
    );
  }
}

/// The last two weeks as minutes per day, against the daily goal.
class _TrendCard extends StatelessWidget {
  const _TrendCard();

  static const _days = 14;
  static const _weekday = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = context.watch<StreakViewModel>();
    final today = streak.today;
    final days = [
      for (var i = _days - 1; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final minutes = [for (final d in days) streak.secondsOn(d) / 60];
    final todayMin = minutes.last.floor();
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Minutes a day',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Pill(label: '14 days', dense: true),
              const SizedBox(width: 6),
              Pill(
                label: 'goal ${streak.goalMinutes}',
                color: AppColors.lime,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          HatchedAreaChart(
            values: minutes,
            labels: [
              for (var i = 0; i < days.length; i++)
                i.isEven ? _weekday[days[i].weekday - 1] : '',
            ],
            highlight: days.length - 1,
            highlightLabel: 'Today $todayMin min',
            goal: streak.goalMinutes.toDouble(),
            height: 170,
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
    final count = context.watch<HistoryViewModel>().sessions.length;

    return _EntryCard(
      icon: Icons.history,
      color: AppColors.lime,
      title: 'All sessions',
      subtitle: count == 0
          ? 'Log one you did off-app'
          : '$count logged · tap to edit or add',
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
    );
  }
}

/// Way into backup. Sits under the history on purpose: this is the screen where
/// a user can see how much they'd have to lose.
class _BackupEntryCard extends StatelessWidget {
  const _BackupEntryCard();

  @override
  Widget build(BuildContext context) {
    return _EntryCard(
      icon: Icons.backup_outlined,
      color: AppColors.sky,
      title: 'Backup',
      subtitle: 'Save a copy, or bring one over from another phone',
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const BackupScreen())),
    );
  }
}

/// Shared look for the tappable rows at the foot of the report: flat colour
/// blocks stacked like cards.
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOn(color);
    return ColorBlock(
      color: color,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13,
                    color: ink.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
        ],
      ),
    );
  }
}
