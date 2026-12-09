import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/purchase_service.dart';
import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/access_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../backup/backup_screen.dart';
import '../widgets/design_kit.dart';
import '../widgets/legal_links.dart';

/// Shown in place of the progress screens once the free period is over, and as
/// the disclosure step before it begins.
///
/// App Store guideline 3.1.1 requires that, *before* a trial starts, the app
/// states how long it lasts, what stops working when it ends, and what full
/// access costs. All three are spelled out here rather than buried in the store
/// listing — and the same screen doubles as the wall afterwards, so the promise
/// and the wall can never drift apart.
class PaywallView extends StatelessWidget {
  const PaywallView({super.key, this.onTrialStarted, this.onNotNow});

  /// Called after the free period has been started from the intro variant.
  final VoidCallback? onTrialStarted;

  /// Puts the offer aside and opens the free timer. Only the screen shown
  /// straight after onboarding has it; a locked tab is left by switching tabs.
  final VoidCallback? onNotNow;

  @override
  Widget build(BuildContext context) {
    final isBass =
        context.watch<AppViewModel>().filter == InstrumentFilter.bass;
    final theme = Theme.of(context);
    final access = context.watch<AccessViewModel>();
    final price = access.unlockPrice;
    // Anyone who never started the free period is offered it, here and on a
    // locked tab alike: telling them it is "over" would be untrue.
    final isIntro = !access.trialStarted && !access.unlocked;

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Headline(
                    isIntro ? 'Your first 7 days' : 'Your progress is waiting',
                    size: isIntro ? 48 : 40,
                  ),
                  SizedBox(height: isIntro ? 14 : 10),
                  Text(
                    isIntro
                        ? "Everything is free for ${Products.trialLength.inDays} days\nIt's not a subscription, so you won't see it in Subscriptions\nAfter that, a one-time purchase keeps the calendar${isBass ? ', full history and the roadmap' : ' and full history'}"
                        : 'The free period is over\nEverything you logged is '
                              'still here\nUnlock to see it again',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: AppColors.textDim,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: isIntro ? 24 : 16),
                  const _Line(
                    color: AppColors.lime,
                    icon: Icons.timer_outlined,
                    title: 'The timer stays free, always',
                    // The free report sits here, with what stays free: under
                    // the lock card it read as one more thing being taken.
                    body:
                        'You never have to pay to practice, and all your '
                        'sessions are saved\n'
                        'This week\'s report stays free',
                  ),
                  _Line(
                    color: AppColors.sky,
                    icon: Icons.lock_outline,
                    title: 'What Pro unlocks',
                    // The roadmap exists for bass only; nobody is sold a
                    // path their instrument does not have yet.
                    body: isBass
                        ? 'The month calendar, the full session history and '
                              'the roadmap'
                        : 'The month calendar and the full session history',
                  ),
                  _Line(
                    color: AppColors.sun,
                    icon: Icons.check_circle_outline,
                    title: price == null
                        ? 'One payment, no subscription'
                        : 'One payment of $price, no subscription',
                    body:
                        'Pay once, keep it forever, on all devices with your Apple ID',
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              children: [
                // An empty answer from the store is not an error, but it still
                // leaves the buttons with no price; say so and offer a retry
                // instead of showing a dead button.
                if (!access.loading &&
                    price == null &&
                    !(isIntro && access.canStartTrial)) ...[
                  Text(
                    "The App Store isn't answering right now",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.gap,
                    ),
                  ),
                  TextButton(
                    onPressed: access.busy ? null : access.load,
                    child: const Text('Try again'),
                  ),
                  const SizedBox(height: 4),
                ] else if (access.error != null) ...[
                  Text(
                    "The store didn't respond\nCheck your connection and try "
                    'again',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.gap,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  // The trial is not offered until the price it leads to is on
                  // screen (guideline 3.1.1).
                  onPressed:
                      access.busy ||
                          (isIntro ? !access.canStartTrial : price == null)
                      ? null
                      : () async {
                          if (isIntro) {
                            await access.startTrial();
                            if (access.error == null) onTrialStarted?.call();
                          } else {
                            await access.unlock();
                          }
                        },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(58),
                    textStyle: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: access.busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          isIntro
                              ? 'Start my ${Products.trialLength.inDays} days'
                              : price == null
                              ? 'Unlock'
                              : 'Unlock for $price',
                        ),
                ),
                // Someone ready to pay should not have to sit through a trial
                // first.
                if (isIntro && price != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: access.busy ? null : access.unlock,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text('Or unlock now for $price'),
                  ),
                ],
                const SizedBox(height: 4),
                if (onNotNow != null)
                  TextButton(
                    onPressed: access.busy ? null : onNotNow,
                    child: const Text('Not now, go to the timer'),
                  ),
                // One row of small links under the button, so the button sits
                // low, under the thumb: as three stacked links they took half
                // the screen and pushed it up to the middle (tester's note).
                // Restore is required for non-consumables; backup is the only
                // route to the data once the wall is up.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _SmallLink(
                      label: 'Restore purchases',
                      onTap: access.busy ? null : access.restore,
                    ),
                    if (!isIntro) ...[
                      const _Dot(),
                      _SmallLink(
                        label: 'Back up',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BackupScreen(),
                          ),
                        ),
                      ),
                    ],
                    const _Dot(),
                    _SmallLink(
                      label: 'Privacy',
                      onTap: () => openLegalPage(context, LegalUrls.privacy),
                    ),
                  ],
                ),
                if (access.restoreNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      access.restoreNote!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallLink extends StatelessWidget {
  const _SmallLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white70,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      minimumSize: const Size(44, 44),
      textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 13),
    ),
    child: Text(label),
  );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) =>
      const Text('·', style: TextStyle(color: Colors.white38));
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOn(color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ColorBlock(
        color: color,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 20,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 14,
                      height: 1.35,
                      color: ink.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, color: ink, size: 26),
          ],
        ),
      ),
    );
  }
}
