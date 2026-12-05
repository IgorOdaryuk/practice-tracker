import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/settings_service.dart';
import '../../theme/app_theme.dart';
import '../../models/instrument.dart';
import '../../viewmodels/access_view_model.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/exercises_view_model.dart';
import '../../viewmodels/reminder_view_model.dart';
import '../../viewmodels/plan_view_model.dart';
import '../../viewmodels/streak_view_model.dart';
import '../../viewmodels/timer_view_model.dart';
import '../backup/backup_screen.dart';
import '../paywall/pro_sheet.dart';
import '../widgets/gradient_background.dart';
import '../widgets/design_kit.dart';
import '../widgets/legal_links.dart';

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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: const [
              _ProCard(),
              SizedBox(height: 12),
              _ReminderCard(),
              SizedBox(height: 12),
              _DailyGoalCard(),
              SizedBox(height: 12),
              _MyExercisesCard(),
              SizedBox(height: 12),
              _BackupLink(),
              SizedBox(height: 12),
              _AboutCard(),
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
      color: AppColors.sun,
      title: 'Daily reminder',
      body:
          'One a day, at a time you pick, and nothing on a day you have '
          'already practiced\nIt will not nag you twice',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remind me to practice'),
          value: reminder.enabled,
          onChanged: reminder.busy
              ? null
              : (value) => context.read<ReminderViewModel>().setEnabled(value),
        ),
        if (reminder.permissionRefused)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Notifications are switched off for this app\nTurn them on in '
              'your phone settings first',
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
class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard();

  Future<void> _pick(BuildContext context, int minutes) async {
    final plan = context.read<PlanViewModel>();
    // The streak is counted against this number, so past days can change
    // meaning the moment it does; the plan's budget is the same number.
    await context.read<StreakViewModel>().setGoalMinutes(minutes);
    await plan.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final goal = context.watch<StreakViewModel>().goalMinutes;
    return _Card(
      icon: Icons.flag_outlined,
      color: AppColors.lime,
      title: 'Daily goal',
      body:
          'A day counts toward your streak once you pass this\nPick one you '
          'can keep on a bad week, not a good one',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final minutes in SettingsService.dailyGoalChoicesMinutes)
              ChoiceChip(
                label: Text('$minutes min'),
                selected: goal == minutes,
                onSelected: (_) => _pick(context, minutes),
              ),
          ],
        ),
      ],
    );
  }
}

/// The exercises the user wrote themselves.
///
/// The built-in list is a starting point, not a syllabus. Both musicians who
/// tried the app described their practice in words that were not on it, which
/// is the whole argument for this card.
class _MyExercisesCard extends StatefulWidget {
  const _MyExercisesCard();

  @override
  State<_MyExercisesCard> createState() => _MyExercisesCardState();
}

class _MyExercisesCardState extends State<_MyExercisesCard> {
  final _name = TextEditingController();
  Instrument? _instrument;
  String? _problem;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Defaults to whatever the user said they play, so the common case is one
  /// field and one button.
  Instrument _defaultInstrument(BuildContext context) {
    return context.read<AppViewModel>().filter.instrument;
  }

  Future<void> _add() async {
    if (_saving) return;
    final exercises = context.read<ExercisesViewModel>();
    final instrument = _instrument ?? _defaultInstrument(context);
    setState(() {
      _saving = true;
      _problem = null;
    });
    final added = await exercises.add(_name.text, instrument);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (added) {
        _name.clear();
      } else {
        // Say which of the three it was; "couldn't add" tells nobody anything.
        final trimmed = _name.text.trim();
        _problem = trimmed.isEmpty
            ? 'Give it a name first'
            : trimmed.length > ExercisesViewModel.maxNameLength
            ? 'That name is too long\nKeep it under '
                  '${ExercisesViewModel.maxNameLength} characters'
            : exercises.exercises.length >= ExercisesViewModel.maxCustom
            ? 'That is as many as the picker can usefully hold'
            : 'You already have one by that name';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercises = context.watch<ExercisesViewModel>();
    final instrument = _instrument ?? _defaultInstrument(context);

    return _Card(
      icon: Icons.playlist_add,
      color: AppColors.coral,
      title: 'Your own exercises',
      body:
          'Rudiments, right-hand work, that one lick that will not sit, '
          'whatever you actually practice\nThey show up in the timer alongside '
          'the built-in ones',
      children: [
        for (final exercise in exercises.exercises)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(exercise.name),
            subtitle: Text(exercise.instrument.label),
            trailing: IconButton(
              icon: const Icon(Icons.close, size: 20),
              tooltip: 'Remove',
              onPressed: () {
                context.read<PlanViewModel>().dropExercise(exercise.id);
                context.read<TimerViewModel>().forgetExercise(exercise.id);
                context.read<ExercisesViewModel>().remove(exercise.id);
              },
            ),
          ),
        if (exercises.exercises.isNotEmpty) const SizedBox(height: 8),
        TextField(
          controller: _name,
          maxLength: ExercisesViewModel.maxNameLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: const InputDecoration(
            hintText: 'Paradiddles, left-hand stretch…',
            counterText: '',
          ),
        ),
        const SizedBox(height: 8),
        // Six instruments do not fit one row on a phone, so the chips wrap
        // and the button sits on its own line underneath.
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in Instrument.values)
              ChoiceChip(
                label: Text(option.label),
                selected: instrument == option,
                onSelected: (_) => setState(() => _instrument = option),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _saving ? null : _add,
            child: const Text('Add'),
          ),
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _problem!,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gap),
            ),
          ),
        // Removing one must not look like it deletes the practice behind it.
        if (exercises.exercises.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Removing one keeps every session you logged against it',
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
            ),
          ),
      ],
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard();

  @override
  Widget build(BuildContext context) {
    final access = context.watch<AccessViewModel>();
    if (!access.hasStore) return const SizedBox.shrink();
    final price = access.unlockPrice;
    return _Card(
      icon: Icons.workspace_premium_outlined,
      color: AppColors.lime,
      title: access.unlocked ? 'Pro' : 'Unlock Pro',
      body: access.unlocked
          ? 'Unlocked, yours for good\nWeekly report, month calendar, streak, full history'
          : 'Weekly report, month calendar, streak and the full session history\n'
                'One payment${price == null ? '' : ' of $price'}, no subscription, '
                'you can buy it any time, also during the free days',
      children: [
        OutlinedButton(
          onPressed: () => showProSheet(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(access.unlocked ? 'What Pro includes' : 'See Pro'),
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
      color: AppColors.sky,
      title: 'Backup',
      body:
          'Your practice lives on this phone only\nKeep a copy somewhere that '
          'outlives it',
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

/// Privacy policy, support and the licences of what the app is built from.
class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      icon: Icons.info_outline,
      color: AppColors.violetDeep,
      title: 'About',
      body:
          'Nothing you log is ever sent to us\nIt leaves this phone only in '
          'a backup file you send yourself or in your own iCloud backup',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Privacy policy'),
          trailing: const Icon(Icons.open_in_new, size: 20),
          onTap: () => openLegalPage(context, LegalUrls.privacy),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Support'),
          trailing: const Icon(Icons.open_in_new, size: 20),
          onTap: () => openLegalPage(context, LegalUrls.support),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Licenses'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Practice Journal',
          ),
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
    required this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> children;

  /// The colour of the card's badge, so each section reads as its own block.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // GlassCard carries a transparent Material, so the ListTiles inside still
    // paint their ripple.
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.inkOn(color), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textDim,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
