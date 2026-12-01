import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';
import '../paywall/pro_sheet.dart';

/// "5 days of full access left" on the screens the trial unlocks, so the
/// paywall never arrives unannounced. Renders nothing outside the trial.
class TrialNotice extends StatelessWidget {
  const TrialNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final access = context.watch<AccessViewModel>();
    // Without a store (desktop, dev builds) nothing ever locks, so there is
    // nothing to count down to.
    if (!access.hasStore || !access.trialActive) return const SizedBox.shrink();
    final left = access.trialTimeLeft;
    final lastDay = left < const Duration(days: 1);
    final text =
        '${_short(left)} of free access left. Nothing is charged unless you tap Unlock.';
    final color = lastDay ? AppColors.gap : AppColors.violet;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showProSheet(context),
        child: Row(
          children: [
            Icon(Icons.lock_clock_outlined, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Pro ›',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "6 days 14 h" while a day or more is left, "9 h 20 min" in the last day.
String _short(Duration d) {
  final days = d.inDays;
  final hours = d.inHours % 24;
  final minutes = d.inMinutes % 60;
  if (days >= 1) {
    final dayText = days == 1 ? '1 day' : '$days days';
    return hours == 0 ? dayText : '$dayText $hours h';
  }
  if (d.inHours >= 1) return '${d.inHours} h $minutes min';
  return '${d.inMinutes < 1 ? 1 : d.inMinutes} min';
}
