import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/bass_roadmap.dart';
import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/path_view_model.dart';
import '../widgets/design_kit.dart';
import '../widgets/trial_notice.dart';

/// "Your Path" tab: the roadmap built from the chosen goal + years, as an
/// ordered list of stages. The first stage not yet ticked off is "now"; a tap
/// on a stage ticks it, a second tap unticks it.
class YourPathScreen extends StatelessWidget {
  const YourPathScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppViewModel>();
    final goal = app.goalId == null ? null : goalById(app.goalId!);

    // The roadmap is written for bass only. Every other instrument gets an
    // honest placeholder instead of a bass syllabus it would be paying for.
    final body = switch (app.filter) {
      InstrumentFilter.bass =>
        goal == null ? const _NoGoal() : _Roadmap(goal: goal, years: app.years),
      InstrumentFilter.guitar => const _ComingSoon(noun: 'guitar'),
      InstrumentFilter.drums => const _ComingSoon(noun: 'drums'),
      InstrumentFilter.piano => const _ComingSoon(noun: 'piano'),
      InstrumentFilter.vocals => const _ComingSoon(noun: 'vocals'),
      InstrumentFilter.other => const _ComingSoon(noun: 'your instrument'),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your path'),
        titleSpacing: kPagePadding,
      ),
      body: body,
    );
  }
}

class _Roadmap extends StatelessWidget {
  const _Roadmap({required this.goal, required this.years});

  final BassGoal goal;
  final int years;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = experienceFromYears(years);
    final stages = buildRoadmap(goal, level);
    final path = context.watch<PathViewModel>();
    final current = path.current(stages);
    final doneCount = stages.where((s) => path.isDone(s.id)).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(kPagePadding, 4, kPagePadding, 28),
      children: [
        const TrialNotice(),
        Headline(goal.label, size: 38),
        const SizedBox(height: 12),
        Text(
          '${_levelLabel(level)} · $doneCount of ${stages.length} stages done',
          style: theme.textTheme.titleSmall?.copyWith(
            color: AppColors.violet,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        TickStrip(total: stages.length * 4, lit: doneCount * 4, height: 16),
        const SizedBox(height: 10),
        Text(
          current == null
              ? 'Every stage ticked\nTap one to work on it again'
              : 'Already know a stage? Tap it to mark it done',
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textDim),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < stages.length; i++)
          _StageTile(
            index: i + 1,
            stage: stages[i],
            isCurrent: stages[i].id == current?.id,
            isDone: path.isDone(stages[i].id),
            isLast: i == stages.length - 1,
            color: AppColors.blocks[(i + 1) % AppColors.blocks.length],
            onTap: () => path.toggle(stages[i].id),
          ),
      ],
    );
  }

  String _levelLabel(ExperienceLevel level) => switch (level) {
    ExperienceLevel.beginner => 'Beginner',
    ExperienceLevel.intermediate => 'Intermediate',
    ExperienceLevel.advanced => 'Advanced',
  };
}

class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.index,
    required this.stage,
    required this.isCurrent,
    required this.isDone,
    required this.isLast,
    required this.color,
    required this.onTap,
  });

  final int index;
  final RoadmapStage stage;
  final bool isCurrent;
  final bool isDone;
  final bool isLast;

  /// The colour of this stage's number badge.
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The current stage is a solid violet block; the rest are glass with a
    // coloured badge. Done stages step back (dimmer text, a tick instead of
    // the number) but stay readable: the list is still the map of the path.
    final titleColor = isDone ? Colors.white54 : Colors.white;
    final itemColor = isDone
        ? Colors.white38
        : (isCurrent
              ? Colors.white.withValues(alpha: 0.85)
              : AppColors.textDim);
    final badgeColor = isDone
        ? Colors.white.withValues(alpha: 0.10)
        : (isCurrent ? Colors.white : color);
    final badge = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle),
      child: isDone
          ? const Icon(Icons.check, size: 20, color: AppColors.lime)
          : Text(
              '$index',
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isCurrent
                    ? AppColors.violetDeep
                    : AppColors.inkOn(badgeColor),
              ),
            ),
    );
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        badge,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      stage.title,
                      style: TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 20,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: titleColor,
                      ),
                    ),
                  ),
                  if (isCurrent)
                    const Pill(
                      label: 'now',
                      color: AppColors.lime,
                      filled: true,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (final item in stage.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '· $item',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: itemColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: isCurrent
          ? ColorBlock(
              color: AppColors.violetDeep,
              padding: const EdgeInsets.all(16),
              onTap: onTap,
              child: content,
            )
          : GlassCard(
              radius: 28,
              padding: const EdgeInsets.all(16),
              onTap: onTap,
              child: content,
            ),
    );
  }
}

/// Opens a stage's lesson video in the YouTube app / browser.
///
/// Public so its failure paths can be tested directly: the links are entered by
/// hand and are the one place in this screen that can throw. Currently unused
/// on the path — lessons are behind paid access and not filmed yet — but this
/// is the button they will ship on.
class WatchButton extends StatelessWidget {
  const WatchButton({super.key, required this.url});

  final String url;

  Future<void> _open(BuildContext context) async {
    // Lesson links are typed in by hand. A malformed one makes Uri.parse throw,
    // and a scheme nothing can open makes launchUrl throw — neither should take
    // the app down when someone taps a lesson.
    var opened = false;
    final uri = Uri.tryParse(url);
    if (uri != null) {
      try {
        // In-app browser, not the YouTube app: browsing the path is how the
        // roadmap gets chosen, and a lesson that ejects you from the app has
        // no visible way back. The sheet's own Done button returns here.
        opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Couldn't open the video")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: () => _open(context),
        icon: const Icon(Icons.play_circle_outline, size: 18),
        label: const Text('Watch lesson'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.violet,
          side: const BorderSide(color: AppColors.cardBorder),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.noun});

  /// "guitar" / "drum" / "your instrument", as in "For drum, the timer...".
  final String noun;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      // Top 4 like every tab, so the free-access card does not jump when you
      // switch tabs (a tester saw it sit lower here than on Practice).
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        const TrialNotice(),
        const SizedBox(height: 24),
        ColorBlock(
          color: AppColors.violetDeep,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Icon(Icons.route_outlined, size: 40),
              SizedBox(height: 16),
              Headline('The roadmap is written for bass', size: 34),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'The step-by-step path is for bass only for now\nFor $noun, the timer, plan, metronome and report work as usual',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textDim,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _NoGoal extends StatelessWidget {
  const _NoGoal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Text(
          'No goal set yet',
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white60),
        ),
      ),
    );
  }
}
