import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/settings_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/reminder_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../backup/backup_screen.dart';
import '../widgets/gradient_background.dart';

/// The few things worth changing after the first day.
///
/// Reached from the timer, which is the screen that never locks: a reminder is
/// what brings someone back, and the daily goal is the number everything else
/// is measured against. Neither should sit behind the paywall.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: const [
              _ReminderCard(),
              SizedBox(height: 16),
              _DailyGoalCard(),
              SizedBox(height: 16),
              _BackupLink(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reminder = context.watch<ReminderViewModel>();
    final time = TimeOfDay(hour: reminder.hour, minute: reminder.minute);

    return _Card(
      icon: Icons.notifications_none,
      title: 'Daily reminder',
      body:
          'One a day, at a time you pick — and nothing on a day you have '
          'already practised. It will not nag you twice.',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remind me to practise'),
          value: reminder.enabled,
          onChanged: reminder.busy
              ? null
              : (value) => context.read<ReminderViewModel>().setEnabled(value),
        ),
        if (reminder.permissionRefused)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Notifications are switched off for this app. Turn them on in '
              'your phone settings first.',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gap),
            ),
          ),
        if (reminder.enabled)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Time'),
            trailing: Text(
              time.format(context),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: () async {
              final vm = context.read<ReminderViewModel>();
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
              );
              if (picked == null) return;
              await vm.setTime(hour: picked.hour, minute: picked.minute);
            },
          ),
      ],
    );
  }
}

/// The goal set during onboarding used to be permanent, which made it the one
/// number in the app you could get wrong forever. A target that turned out to
/// be too ambitious is abandoned; a target you can lower is kept.
class _DailyGoalCard extends StatefulWidget {
  const _DailyGoalCard();

  @override
  State<_DailyGoalCard> createState() => _DailyGoalCardState();
}

class _DailyGoalCardState extends State<_DailyGoalCard> {
  static const List<int> _choices = [10, 15, 20, 30, 45, 60, 90];

  int? _minutes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seconds = await SettingsService().dailyGoalSeconds();
    if (mounted) setState(() => _minutes = seconds ~/ 60);
  }

  Future<void> _pick(int minutes) async {
    final streak = context.read<StreakViewModel>();
    setState(() => _minutes = minutes);
    await SettingsService().setDailyGoalSeconds(minutes * 60);
    // The streak is counted against this number, so past days can change
    // meaning the moment it does.
    await streak.load();
  }

  @override
  Widget build(BuildContext context) {
    return _Card(
      icon: Icons.flag_outlined,
      title: 'Daily goal',
      body:
          'A day counts towards your streak once you pass this. Pick one you '
          'can keep on a bad week, not a good one.',
      children: [
        if (_minutes == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              for (final minutes in _choices)
                ChoiceChip(
                  label: Text('$minutes min'),
                  selected: _minutes == minutes,
                  onSelected: (_) => _pick(minutes),
                ),
            ],
          ),
      ],
    );
  }
}

class _BackupLink extends StatelessWidget {
  const _BackupLink();

  @override
  Widget build(BuildContext context) {
    return _Card(
      icon: Icons.backup_outlined,
      title: 'Backup',
      body:
          'Your practice lives on this phone only. Keep a copy somewhere that '
          'outlives it.',
      children: [
        OutlinedButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const BackupScreen())),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('Back up or restore'),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.title,
    required this.body,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      // Transparent Material, not decoration alone: the rows inside are
      // ListTiles, and a ListTile paints its ripple onto the nearest Material
      // above it. With only a painted box in between, every tap in this card
      // would land with no feedback at all.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.violet),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.white60,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}
