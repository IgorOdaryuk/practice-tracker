import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/streak_view_model.dart';

/// A month grid heat-map of practice: each day shades from empty → full violet
/// by how much of the daily goal it met. Weeks start on Monday (matching the
/// app's weekly convention); today is ringed; future days are dimmed.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({super.key});

  static const List<String> _weekdayLabels = [
    'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su' //
  ];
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
          '${_monthNames[today.month - 1]} ${today.year}',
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

    return DecoratedBox(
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
  }
}
