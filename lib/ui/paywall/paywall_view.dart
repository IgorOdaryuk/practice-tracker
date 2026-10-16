import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/purchase_service.dart';
import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../backup/backup_screen.dart';

/// Shown in place of the progress screens once the free period is over, and as
/// the disclosure step before it begins.
///
/// App Store guideline 3.1.1 requires that, *before* a trial starts, the app
/// states how long it lasts, what stops working when it ends, and what full
/// access costs. All three are spelled out here rather than buried in the store
/// listing — and the same screen doubles as the wall afterwards, so the promise
/// and the wall can never drift apart.
class PaywallView extends StatelessWidget {
  const PaywallView({super.key, this.onTrialStarted});

  /// Called after the free period has been started from the intro variant.
  final VoidCallback? onTrialStarted;

  bool get _isIntro => onTrialStarted != null;

  @override
  Widget build(BuildContext context) {
    final isBass =
        context.watch<AppViewModel>().filter == InstrumentFilter.bass;
    final theme = Theme.of(context);
    final access = context.watch<AccessViewModel>();
    final price = access.unlockPrice;

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isIntro ? 'Your first 7 days' : 'Your progress is waiting',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isIntro
                        ? 'Everything is open for ${Products.trialLength.inDays} '
                            'days. Practice, and let the app collect what you '
                            'actually played.'
                        : 'The free period is over. Everything you logged is '
                            'still here — unlock to see it again.',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: Colors.white70, height: 1.35),
                  ),
                  const SizedBox(height: 28),
                  const _Line(
                    icon: Icons.timer_outlined,
                    title: 'The timer stays free. Always.',
                    body: 'Practicing is never behind a payment screen, and '
                        'your sessions keep being recorded.',
                  ),
                  _Line(
                    icon: Icons.lock_outline,
                    title: 'What needs unlocking',
                    // The roadmap exists for bass only; nobody is sold a
                    // path their instrument does not have yet.
                    body: isBass
                        ? 'The weekly report, the month calendar, your streak, '
                            'the full session history, the roadmap — and video '
                            'lessons for your path, coming soon.'
                        : 'The weekly report, the month calendar, your streak '
                            'and the full session history.',
                  ),
                  _Line(
                    icon: Icons.check_circle_outline,
                    title: price == null
                        ? 'One payment, no subscription'
                        : 'One payment of $price, no subscription',
                    body: 'Paid once, yours for good — on every device signed '
                        'in to your account.',
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            child: Column(
              children: [
                if (access.error != null) ...[
                  Text(
                    "The store didn't respond. Check your connection and try "
                    'again.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.gap),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: access.busy
                      ? null
                      : () async {
                          if (_isIntro) {
                            await access.startTrial();
                            if (access.error == null) onTrialStarted!();
                          } else {
                            await access.unlock();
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
                          _isIntro
                              ? 'Start my ${Products.trialLength.inDays} days'
                              : price == null
                                  ? 'Unlock'
                                  : 'Unlock for $price',
                        ),
                ),
                const SizedBox(height: 8),
                // Required for non-consumables: a new phone must not mean
                // paying twice.
                TextButton(
                  onPressed: access.busy ? null : access.restore,
                  child: const Text('Restore purchases'),
                ),
                // Locked out of *seeing* the history is not the same as locked
                // out of *owning* it. Once the wall is up this is the only route
                // left to the data, so it has to be here rather than only behind
                // the report it replaced.
                if (!_isIntro)
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BackupScreen(),
                      ),
                    ),
                    child: const Text('Back up or restore my practice'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.violet),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: Colors.white70, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
