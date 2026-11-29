import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';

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
    final days = access.trialDaysLeft;
    final lastDay = days <= 1;
    final color = lastDay ? AppColors.gap : AppColors.violet;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(Icons.lock_clock_outlined, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              lastDay
                  ? 'Last day of full access, nothing charged'
                  : '$days days of full access left, nothing charged',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
