import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../models/practice_session.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/history_view_model.dart';
import '../../viewmodels/streak_view_model.dart';

/// A month grid heat-map of practice: each day shades from empty → full violet
/// by how much of the daily goal it met. Weeks start on Monday (matching the
/// app's weekly convention); today is ringed; future days are dimmed.
///
/// Days open. A drummer described exactly what for: *"смотришь пройденный день,
/// и видишь, что твои задачи не выполнены на 100%, допустим, 70%. и такой, а
/// что я не успел? А почему я это не успел?"* A shade answers "how did I do";
/// only a number and the sessions behind it answer "what happened".
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({super.key});

  static const List<String> _weekdayLabels = [
    'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su' //
  ];
  /// Exposed so the day sheet can title itself without a second copy.
  static String monthName(int month) => _monthNames[month - 1];

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = context.watch<StreakViewModel>();
    final today = streak.today;
    final firstOfMonth = DateTime(today.year, today.month, 1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    // weekday: Mon=1..Sun=7 → leading blanks so the 1st lands under its column.
    final leadingBlanks = firstOfMonth.weekday - 1;

    final cells = <Widget>[
      for (var i = 0; i < leadingBlanks; i++) const _EmptyCell(),
      for (var day = 1; day <= daysInMonth; day++)
        _DayCell(
          date: DateTime(today.year, today.month, day),
          today: today,
          streak: streak,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${monthName(today.month)} ${today.year}',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final label in _weekdayLabels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: Colors.white38),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: cells,
        ),
      ],
    );
  }
}

class _EmptyCell extends StatelessWidget {
  const _EmptyCell();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.today,
    required this.streak,
  });

  final DateTime date;
  final DateTime today;
  final StreakViewModel streak;

  @override
  Widget build(BuildContext context) {
    final isFuture = date.isAfter(today);
    final isToday = date == today;
    final progress = streak.progressOn(date);
    final met = progress >= 1.0;

    // Empty days stay a faint wash; practiced days ramp opacity with progress;
    // met days go solid. Future days are barely visible (nothing to show yet).
    final Color fill;
    if (isFuture) {
      fill = Colors.white.withValues(alpha: 0.03);
    } else if (progress <= 0) {
      fill = Colors.white.withValues(alpha: 0.06);
    } else if (met) {
      fill = AppColors.violetDeep;
    } else {
      fill = AppColors.violetDeep.withValues(alpha: 0.30 + 0.55 * progress);
    }

    final textColor = isFuture
        ? Colors.white24
        : (progress > 0.5 ? Colors.white : Colors.white54);

    final cell = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        border: isToday
            ? Border.all(color: AppColors.violet, width: 2)
            : (met
                ? Border.all(color: AppColors.magenta.withValues(alpha: 0.5))
                : null),
      ),
      child: Center(
        child: Text(
          '${date.day}',
          style: TextStyle(
            color: textColor,
            fontSize: 12,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );

    // A day that has not happened has nothing to explain.
    if (isFuture) return cell;

    return Semantics(
      button: true,
      label: '${date.day}, ${(progress * 100).round()} percent of the goal',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showDayDetail(context, date: date, streak: streak),
        child: cell,
      ),
    );
  }
}

/// What actually happened on one day: the share of the goal, and the sessions
/// that made it up.
void showDayDetail(
  BuildContext context, {
  required DateTime date,
  required StreakViewModel streak,
}) {
  final seconds = streak.secondsOn(date);
  final goal = streak.goalSeconds;
  final percent = goal <= 0 ? 100 : ((seconds / goal) * 100).round();
  final sessions = context
      .read<HistoryViewModel>()
      .sessions
      .where((s) =>
          s.startedAt.year == date.year &&
          s.startedAt.month == date.month &&
          s.startedAt.day == date.day)
      .toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF1B0F38),
    showDragHandle: true,
    builder: (context) => _DayDetail(
      date: date,
      seconds: seconds,
      goalSeconds: goal,
      percent: percent,
      sessions: sessions,
    ),
  );
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({
    required this.date,
    required this.seconds,
    required this.goalSeconds,
    required this.percent,
    required this.sessions,
  });

  final DateTime date;
  final int seconds;
  final int goalSeconds;
  final int percent;
  final List<PracticeSession> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final met = goalSeconds > 0 && seconds >= goalSeconds;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${MonthCalendar.monthName(date.month)} ${date.day}',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              seconds == 0
                  ? 'Nothing logged.'
                  : '$percent% of your goal · '
                      '${Duration(seconds: seconds).compact} of '
                      '${Duration(seconds: goalSeconds).compact}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: met ? AppColors.violet : Colors.white70,
              ),
            ),
            const SizedBox(height: 16),
            if (sessions.isEmpty)
              Text(
                'A day off is a day off. The streak survives one.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.white38),
              )
            else
              for (final session in sessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.circle,
                          size: 8, color: AppColors.violet),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          exerciseById(session.exerciseId)?.name ??
                              session.exerciseId,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        session.duration.compact,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
