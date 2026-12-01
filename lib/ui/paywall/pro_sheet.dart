import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../widgets/design_kit.dart';

/// What Pro is and how to get it, from anywhere in the app, at any time.
///
/// Pro is the one-time unlock. It used to appear only when the free week ran
/// out, so nobody could buy it early and nothing said it existed. This sheet
/// is reachable during the free week (from the notice on the screens and from
/// Settings), says what Pro adds, and has the buy button.
Future<void> showProSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _ProSheet(),
  );
}

class _ProSheet extends StatelessWidget {
  const _ProSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final access = context.watch<AccessViewModel>();
    final isBass =
        context.watch<AppViewModel>().filter == InstrumentFilter.bass;
    final price = access.unlockPrice;
    final benefits = <(IconData, String, String)>[
      (
        Icons.bar_chart_rounded,
        'Weekly report',
        'Minutes per day, sessions, exercises and your best tempo, week by week',
      ),
      (
        Icons.calendar_month_outlined,
        'Month calendar',
        'Every day you practiced, at a glance',
      ),
      (
        Icons.local_fire_department_outlined,
        'Streak',
        'Your daily-goal streak and your best one',
      ),
      (
        Icons.history,
        'Full session history',
        'Every session you ever logged, with notes and tempo',
      ),
      if (isBass)
        (Icons.route_outlined, 'Roadmap', 'The bass path, step by step'),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Headline('Pro', size: 40),
            const SizedBox(height: 6),
            Text(
              access.unlocked
                  ? 'Unlocked. Thank you, it is yours for good'
                  : price == null
                  ? 'One payment, no subscription'
                  : 'One payment of $price, no subscription',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: AppColors.textDim,
              ),
            ),
            if (access.hasStore && access.trialActive) ...[
              const SizedBox(height: 6),
              Text(
                'Your free access is on, everything below is open now. '
                'Buy Pro any time, you do not have to wait for the free '
                'days to end',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.violet,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 16),
            for (final (icon, title, body) in benefits)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: AppColors.lime, size: 24),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            body,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.textDim,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              'The timer, the plan and recording your sessions are free, always',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textDim,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            if (!access.unlocked)
              FilledButton(
                onPressed: access.busy || price == null
                    ? null
                    : () async {
                        await access.unlock();
                        if (context.mounted && access.unlocked) {
                          Navigator.of(context).pop();
                        }
                      },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                child: access.busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        price == null ? 'Unlock Pro' : 'Unlock Pro for $price',
                      ),
              ),
            if (!access.unlocked)
              Center(
                child: TextButton(
                  onPressed: access.busy ? null : access.restore,
                  child: const Text('Restore purchases'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
