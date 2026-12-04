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
/// Days open. A shade answers "how did I do"; only a number and the sessions
/// behind it answer "what happened, and why did I not get there".
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({super.key});

  /// Exposed so the day sheet can title itself without a second copy.
  static String monthName(int month) => _monthNames[month - 1];

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  static const List<String> _weekdayLabels = [
    'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su', //
  ];

  /// How many months back from the current one is on screen. A tester found
  /// only the current month and no way to see what came before.
  int _back = 0;

  /// Earliest month worth paging to: the first one with any practice, or a
  /// year back on a fresh install, so the arrow never leads into nothing.
  int _maxBack(StreakViewModel streak) {
    final first = streak.firstPracticeDay;
    final today = streak.today;
    if (first == null) return 0;
    return (today.year - first.year) * 12 + today.month - first.month;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final streak = context.watch<StreakViewModel>();
    final today = streak.today;
    final maxBack = _maxBack(streak);
    final back = _back.clamp(0, maxBack);
    final firstOfMonth = DateTime(today.year, today.month - back, 1);
    final daysInMonth = DateTime(
      firstOfMonth.year,
      firstOfMonth.month + 1,
      0,
    ).day;
    // weekday: Mon=1..Sun=7 → leading blanks so the 1st lands under its column.
    final leadingBlanks = firstOfMonth.weekday - 1;

    final cells = <Widget>[
      for (var i = 0; i < leadingBlanks; i++) const _EmptyCell(),
      for (var day = 1; day <= daysInMonth; day++)
        _DayCell(
          date: DateTime(firstOfMonth.year, firstOfMonth.month, day),
          today: today,
          streak: streak,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${MonthCalendar.monthName(firstOfMonth.month)} '
                '${firstOfMonth.year}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left),
              onPressed: back < maxBack
                  ? () => setState(() => _back = back + 1)
                  : null,
            ),
            IconButton(
              tooltip: 'Next month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right),
              onPressed: back > 0
                  ? () => setState(() => _back = back - 1)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final label in _weekdayLabels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white60,
                    ),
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

    // Empty days stay a faint wash; met days go solid. A day short of the goal
    // gets only a light tint and an outline: ramped up to near-solid, it read
    // as "goal met" next to a legend that says only met days are filled.
    // Future days are barely visible (nothing to show yet).
    final Color fill;
    if (isFuture) {
      fill = Colors.white.withValues(alpha: 0.03);
    } else if (progress <= 0) {
      fill = Colors.white.withValues(alpha: 0.06);
    } else if (met) {
      fill = AppColors.violetDeep;
    } else {
      fill = AppColors.violet.withValues(alpha: 0.08 + 0.14 * progress);
    }

    final textColor = isFuture
        ? Colors.white24
        : (progress > 0 ? Colors.white : Colors.white54);

    final cell = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(40),
        border: isToday
            ? Border.all(color: Colors.white, width: 2)
            : (met
                  ? null
                  : (progress > 0
                        ? Border.all(
                            color: AppColors.violet.withValues(alpha: 0.6),
                          )
                        : null)),
      ),
      child: Center(
        child: Text(
          '${date.day}',
          style: TextStyle(
            fontFamily: fontFamily,
            color: textColor,
            fontSize: 13,
            fontWeight: isToday || met ? FontWeight.w700 : FontWeight.w500,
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
        borderRadius: BorderRadius.circular(40),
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
  final sessions =
      context
          .read<HistoryViewModel>()
          .sessions
          .where(
            (s) =>
                s.startedAt.year == date.year &&
                s.startedAt.month == date.month &&
                s.startedAt.day == date.day,
          )
          .toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  showModalBottomSheet<void>(
    context: context,
    builder: (context) => _DayDetail(
      date: date,
      seconds: seconds,
      goalSeconds: goal,
      percent: percent,
      sessions: sessions,
    ),
  );
}

/// Minutes for the day sheet, with seconds only when under a minute, so the
/// line reads "8 of 20 min" in the same unit as the goal.
String _minutes(int seconds) =>
    seconds < 60 ? '${seconds}s' : '${seconds ~/ 60}';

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
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    // Full width: a Material 3 sheet sizes to its content otherwise, and a
    // short day left this one hanging in the middle of the screen.
    return SizedBox(
      width: double.infinity,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${MonthCalendar.monthName(date.month)} ${date.day}',
                style: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 32,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                seconds == 0
                    ? (isToday ? 'Nothing yet today' : 'Nothing logged')
                    : '$percent% of your goal · '
                          '${_minutes(seconds)} of ${goalSeconds ~/ 60} min',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: met ? AppColors.violet : Colors.white70,
                ),
              ),
              const SizedBox(height: 16),
              if (sessions.isEmpty)
                Text(
                  isToday
                      ? 'The day is not over\nYour streak waits until midnight'
                      : 'A day under your goal breaks the streak',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white60,
                  ),
                )
              else
                for (final session in sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.circle,
                          size: 8,
                          color: AppColors.violet,
                        ),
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
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white60,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
