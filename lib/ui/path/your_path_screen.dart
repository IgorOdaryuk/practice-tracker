import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/bass_roadmap.dart';
import '../../models/instrument.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/app_view_model.dart';
import '../../viewmodels/path_view_model.dart';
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

    // The roadmap is written for bass only. Guitar and drums get an honest
    // placeholder instead of a bass syllabus they would be paying for.
    final body = switch (app.filter) {
      InstrumentFilter.bass => goal == null
          ? const _NoGoal()
          : _Roadmap(goal: goal, years: app.years),
      InstrumentFilter.guitar => const _ComingSoon(noun: 'guitar'),
      InstrumentFilter.drums => const _ComingSoon(noun: 'drum'),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Your path')),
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
      padding: const EdgeInsets.all(20),
      children: [
        const TrialNotice(),
        Text(
          goal.label,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${_levelLabel(level)} · $doneCount of ${stages.length} stages done',
          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white60),
        ),
        const SizedBox(height: 4),
        Text(
          current == null
              ? 'Every stage ticked. Tap one to work on it again.'
              : 'Already own a stage? Tap it to tick it off.',
          style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
        ),
        const SizedBox(height: 24),
        for (var i = 0; i < stages.length; i++)
          _StageTile(
            index: i + 1,
            stage: stages[i],
            isCurrent: stages[i].id == current?.id,
            isDone: path.isDone(stages[i].id),
            isLast: i == stages.length - 1,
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
    required this.onTap,
  });

  final int index;
  final RoadmapStage stage;
  final bool isCurrent;
  final bool isDone;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Done stages step back (dimmer text, a tick instead of the number) but
    // stay fully readable: the list is still the map of the whole path.
    final titleColor = isDone ? Colors.white54 : Colors.white;
    final itemColor = isDone ? Colors.white38 : Colors.white70;
    return Stack(
      children: [
        // Connecting line from just below this node down to the tile's bottom,
        // so it meets the next node. Positioned (not Expanded inside an
        // IntrinsicHeight) so wrapping item text can't cause a bottom overflow.
        if (!isLast)
          const Positioned(
            left: 16,
            top: 34,
            bottom: 0,
            child: SizedBox(
              width: 2,
              child: ColoredBox(color: AppColors.cardBorder),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : 22),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent || isDone
                        ? AppColors.violetDeep.withValues(
                            alpha: isDone ? 0.55 : 1,
                          )
                        : AppColors.card,
                    border: Border.all(
                      color: isCurrent
                          ? AppColors.violet
                          : AppColors.cardBorder,
                      width: isCurrent ? 2 : 1,
                    ),
                  ),
                  child: isDone
                      ? const Icon(Icons.check, size: 18, color: Colors.white)
                      : Text(
                          '$index',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isCurrent ? Colors.white : Colors.white54,
                          ),
                        ),
                ),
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
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                          ),
                          if (isCurrent)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.violetDeep.withValues(
                                  alpha: 0.35,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.violet.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              child: Text(
                                'now',
                                style: TextStyle(
                                  color: AppColors.violet,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
                      if (stage.videoUrl != null) ...[
                        const SizedBox(height: 8),
                        const _LessonComingSoon(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Marks a stage whose video lesson is part of paid access and not filmed yet.
///
/// The lessons are a paid feature by design — the free tier is logging your
/// practice and seeing your progress. The content itself is being produced
/// per instrument, so until it lands this is a promise, not a button: no tap
/// target, nothing to mislead.
class _LessonComingSoon extends StatelessWidget {
  const _LessonComingSoon();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.violetDeep.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.violet.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 14, color: AppColors.violet),
          const SizedBox(width: 6),
          Text(
            'Video lesson · full access · coming soon',
            style: TextStyle(
              color: AppColors.violet,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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

  /// "guitar" / "drum", as in "a drum roadmap".
  final String noun;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const TrialNotice(),
        const SizedBox(height: 40),
        const Icon(Icons.route_outlined, size: 48, color: AppColors.violet),
        const SizedBox(height: 16),
        Text(
          'A $noun roadmap is coming',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'The step-by-step path is written for bass first. Until the $noun '
          'one is ready, the timer, plan, metronome and report all work for '
          'you exactly as they do for everyone.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: Colors.white70, height: 1.4),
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
          'No goal set yet.',
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white60),
        ),
      ),
    );
  }
}
