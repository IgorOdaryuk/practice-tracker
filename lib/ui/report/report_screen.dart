import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../../models/instrument.dart';
import '../../viewmodels/history_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/report_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../backup/backup_screen.dart';
import '../history/history_screen.dart';
import '../paywall/pro_sheet.dart';
import '../widgets/trial_notice.dart';
import '../widgets/beats_pill.dart';
import '../widgets/weekly_report.dart';
import '../widgets/design_kit.dart';
import 'month_calendar.dart';
import 'streak_card.dart';
import '../widgets/exercise_names.dart';

/// Report tab: the streak, the month calendar, this week's coverage graph, and
/// the ways into the full session history and into backup.
///
/// Since 1.0.8 the tab stays open after the free period: this week is free
/// (the numbers, the last 7 days, coverage). What reaches further back, the
/// calendar month by month and the full session list, is what Pro buys.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    watchExerciseNames(context);
    final theme = Theme.of(context);
    final filter = context.watch<AppViewModel>().filter;
    final report = context.watch<ReportViewModel>();
    final streak = context.read<StreakViewModel>();
    // The Exercises tile follows today's plan, not the library: a tester saw
    // 0/5 with an empty plan and 0/6 with three lines in it (25.12). A line
    // counts once it is ticked in the plan, so the two always agree.
    final plan = context.watch<PlanViewModel>();
    final lines = plan.plan.items;
    final ticked = lines.where(plan.isDone).length;
    final left = lines.length - ticked;

    final streakData = context.watch<StreakViewModel>();
    final full = context.watch<AccessViewModel>().hasAccess;

    return Scaffold(
      appBar: AppBar(
        // Named like its tab: streak and month calendar sit above the week, so
        // 'This week' undersold it.
        title: const Text('Report'),
        titleSpacing: kPagePadding,
        actions: const [BeatsPill()],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([report.load(), streak.load()]),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(kPagePadding, 4, kPagePadding, 28),
          children: [
            const TrialNotice(),
            const StreakCard(),
            const SizedBox(height: 12),
            // This week in four numbers, two by two.
            Row(
              children: [
                Expanded(
                  child: KpiTile.time(
                    label: 'Practiced',
                    time: report.total,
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
                    value: '$ticked/${lines.length}',
                    color: AppColors.lime,
                    icon: Icons.grid_view_rounded,
                    pill: Pill(
                      label: lines.isEmpty
                          ? 'no plan today'
                          : left == 0
                          ? 'plan done today'
                          : '$left left today',
                      color: lines.isNotEmpty && left == 0
                          ? AppColors.lime
                          : lines.isEmpty
                          ? AppColors.textDim
                          : AppColors.gap,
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
                    // Counts days that met the daily goal, not days played: a
                    // tester with one short day saw 0 and asked how it is
                    // measured. The pill says it.
                    pill: Pill(
                      label: 'days at ${streakData.goalMinutes} min',
                      color: AppColors.coral,
                      dense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _TrendCard(),
            if (full) ...[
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
                'Filled: goal met\nOutlined: practiced, but under the goal',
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
            ],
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
              'What you practiced this week and what you skipped',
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
            if (full)
              _HistoryEntryCard(filter: filter)
            else
              const _ProEntryCard(),
            const SizedBox(height: 10),
            const _BackupEntryCard(),
          ],
        ),
      ),
    );
  }
}

/// The last 7 days as minutes per day, against the daily goal.
///
/// Was 14 days labelled every other day ("S M W F S T T"), which a tester
/// could not read. Seven points, each with its own day under it.
class _TrendCard extends StatelessWidget {
  const _TrendCard();

  static const _days = 7;
  static const _weekday = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  @override
  Widget build(BuildContext context) {
    final streak = context.watch<StreakViewModel>();
    final today = streak.today;
    final days = [
      for (var i = _days - 1; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final minutes = [for (final d in days) streak.secondsOn(d) / 60];
    final todayMin = minutes.last.floor();
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Minutes a day', style: cardLabelStyle(context)),
              ),
              const Pill(label: '7 days', dense: true),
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
                _weekday[days[i].weekday - 1],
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
          ? 'Add one you did without the app'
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

/// In place of the calendar and the session list after the free period: what
/// is further back than this week, and the way to Pro.
class _ProEntryCard extends StatelessWidget {
  const _ProEntryCard();

  @override
  Widget build(BuildContext context) {
    return _EntryCard(
      icon: Icons.lock_open_rounded,
      color: AppColors.violetDeep,
      title: 'Every month and every session',
      subtitle:
          'This week is free\nThe calendar and all past sessions come with Pro',
      onTap: () => showProSheet(context),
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
      subtitle: 'Save a backup or restore one from another phone',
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
