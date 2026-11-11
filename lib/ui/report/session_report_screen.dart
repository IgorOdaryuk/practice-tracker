import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../models/rewards.dart';
import '../../theme/app_theme.dart';
import '../../utils/duration_format.dart';
import '../../viewmodels/app_view_model.dart';
import '../widgets/exercise_visuals.dart';
import '../widgets/gradient_background.dart';
import '../widgets/reward_glyphs.dart';
import '../widgets/design_kit.dart';
import '../widgets/weekly_report.dart';

/// Shown right after a session is saved: what you just did, Beats earned, and
/// this week's coverage graph so the gaps are front-and-centre.
class SessionReportScreen extends StatelessWidget {
  const SessionReportScreen({
    super.key,
    required this.exercise,
    required this.duration,
    this.hitTarget = false,
  });

  final Exercise exercise;
  final Duration duration;

  /// The run was a planned length that ran its course: never teased.
  final bool hitTarget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = context.read<AppViewModel>().filter;
    final beatsEarned = beatsFromSeconds(duration.inSeconds);

    // Own opaque backdrop so this pushed route fully covers the screen behind it
    // during the transition — otherwise the transparent scaffold lets the
    // practice screen show through and the two appear to overlap.
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Session complete'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SessionVerdict(duration: duration, hitTarget: hitTarget),
                const SizedBox(height: 20),
                GlassCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.violetDeep,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          iconForExercise(exercise.id),
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          exercise.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        duration.compact,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.violet,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                // A few seconds earn nothing, and a celebration of "+0" reads
                // as the app mocking itself.
                if (beatsEarned > 0) ...[
                  const SizedBox(height: 12),
                  ColorBlock(
                    color: AppColors.sun,
                    child: Row(
                      children: [
                        const BeatsNote(size: 40, color: AppColors.navyDeep),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '+$beatsEarned Beats',
                              style: const TextStyle(
                                fontFamily: fontFamily,
                                fontSize: 32,
                                height: 1.05,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.2,
                              ),
                            ),
                            const Text('earned this session'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Text(
                  'YOUR WEEK',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'What you played, and where the gaps still are',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textDim,
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                  child: WeeklyReport(filter: filter),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How seriously to take a session, by how long it ran. Short sessions get
/// teased rather than praised — this doubles as protection against someone
/// tapping start/stop just to farm the "Nice work" screen.
enum _Effort { tooShort, medium, solid }

_Effort _effortFor(Duration duration) {
  final seconds = duration.inSeconds;
  if (seconds <= teaseUpToSeconds) return _Effort.tooShort; // ≤ 5:00
  if (seconds <= 600) return _Effort.medium; // 5:01–10:00
  return _Effort.solid; // > 10:00
}

/// The reactive header on the session-complete screen. For the middle tier it
/// asks whether the user was distracted, then reacts to their answer.
class _SessionVerdict extends StatefulWidget {
  const _SessionVerdict({required this.duration, required this.hitTarget});

  final Duration duration;
  final bool hitTarget;

  @override
  State<_SessionVerdict> createState() => _SessionVerdictState();
}

class _SessionVerdictState extends State<_SessionVerdict> {
  bool? _wasScrolling; // null until the middle-tier question is answered

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The app set a planned run's length itself, so finishing it is a full
    // session whatever the clock says.
    final effort = widget.hitTarget
        ? _Effort.solid
        : _effortFor(widget.duration);

    String title;
    String subtitle;
    Widget? actions;

    switch (effort) {
      case _Effort.tooShort:
        title = 'Done already?';
        subtitle =
            'That barely counts as a warm-up\n'
            'A real session is just getting started, so come back and give it '
            'a proper go';
      case _Effort.solid:
        title = 'Nice work!';
        subtitle = "That's how the gaps close\nKeep showing up like that";
      case _Effort.medium:
        if (_wasScrolling == null) {
          title = 'Not bad';
          subtitle =
              "You could've gone a little longer\n"
              'And be honest, were you scrolling your phone the whole time?';
          actions = Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _wasScrolling = true),
                  child: const Text('Yeah, I was'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => setState(() => _wasScrolling = false),
                  child: const Text('No, locked in'),
                ),
              ),
            ],
          );
        } else if (_wasScrolling == false) {
          title = 'Haha, just kidding';
          subtitle = 'Respect, keep that focus and the gaps close fast';
        } else {
          title = 'Yeah… I figured';
          subtitle =
              'Progress depends entirely on your focus\n'
              "Be here while you're here: the timer only counts, it can't "
              'concentrate for you';
        }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Headline(title, size: 44),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: AppColors.textDim,
            height: 1.35,
          ),
        ),
        if (actions != null) ...[const SizedBox(height: 16), actions],
      ],
    );
  }
}
