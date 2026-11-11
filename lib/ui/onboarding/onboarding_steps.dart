import 'package:flutter/material.dart';

import '../../models/bass_roadmap.dart';
import '../../theme/app_theme.dart';
import '../widgets/design_kit.dart';

/// Shared scaffold for an onboarding step: a big heading, a lead paragraph,
/// the step's body, and a primary button pinned to the bottom.
class StepScaffold extends StatelessWidget {
  const StepScaffold({
    super.key,
    required this.title,
    required this.lead,
    required this.child,
    required this.buttonLabel,
    required this.onContinue,
  });

  final String title;
  final String lead;
  final Widget child;
  final String buttonLabel;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // 56 on top leaves room for the flow's back arrow.
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Headline(title, size: 38),
          const SizedBox(height: 12),
          Text(
            lead,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textDim,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          Expanded(child: child),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onContinue,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}

const _goalColors = [
  AppColors.lime,
  AppColors.sky,
  AppColors.sun,
  AppColors.coral,
  AppColors.pink,
  AppColors.mint,
  AppColors.violet,
  AppColors.magenta,
];

// --- Step: daily time commitment (doubles as the streak goal) --------------

class DailyTimeStep extends StatefulWidget {
  const DailyTimeStep({super.key, required this.onDone});

  final ValueChanged<int> onDone; // minutes per day

  @override
  State<DailyTimeStep> createState() => _DailyTimeStepState();
}

class _DailyTimeStepState extends State<DailyTimeStep> {
  static const _options = [10, 15, 20, 30, 45, 60];
  int? _minutes;

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      title: 'How much time can you dedicate to practice each day?',
      // No roadmap promise here: only bass has one so far.
      lead:
          'Even 20–30 focused minutes a day builds real skill\nPick what you '
          'can honestly keep, this is your daily streak goal',
      buttonLabel: 'Continue',
      onContinue: _minutes == null ? null : () => widget.onDone(_minutes!),
      // A fixed three-column grid of big numbers so the rows line up.
      child: Align(
        alignment: Alignment.topLeft,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final m in _options)
                  SizedBox(
                    width: width,
                    height: width * 0.92,
                    child: _MinuteTile(
                      minutes: m,
                      selected: _minutes == m,
                      onTap: () => setState(() => _minutes = m),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MinuteTile extends StatelessWidget {
  const _MinuteTile({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'min',
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white70 : AppColors.textDim,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.bottomLeft,
          child: Text(
            '$minutes',
            style: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 44,
              height: 1,
              fontWeight: FontWeight.w700,
              letterSpacing: -2,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
    const pad = EdgeInsets.fromLTRB(14, 12, 12, 12);
    return selected
        ? ColorBlock(
            color: AppColors.violetDeep,
            radius: 22,
            padding: pad,
            onTap: onTap,
            child: content,
          )
        : GlassCard(radius: 22, padding: pad, onTap: onTap, child: content);
  }
}

// --- Step: focus gate ------------------------------------------------------

class FocusStep extends StatefulWidget {
  const FocusStep({super.key, required this.onReady});

  final VoidCallback onReady;

  @override
  State<FocusStep> createState() => _FocusStepState();
}

class _FocusStepState extends State<FocusStep> {
  /// null until the user has picked one of the two answers.
  bool? _ready;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StepScaffold(
      title: "Let's lock in your focus",
      lead:
          'Progress depends entirely on focus\nThe app only counts, it '
          "can't concentrate for you\nBe honest about right now",
      // "Not ready" no longer locks the funnel: the answer is honest either
      // way, and a disabled button with no way back was a dead end.
      buttonLabel: _ready == false ? 'Continue anyway' : "I'm ready",
      onContinue: _ready == null ? null : widget.onReady,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceCard(
              color: AppColors.lime,
              selected: _ready == true,
              onTap: () => setState(() => _ready = true),
              leading: const Icon(Icons.self_improvement),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Text(
                "I'm in a quiet place and ready to begin",
                style: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 17,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ChoiceCard(
              color: AppColors.coral,
              selected: _ready == false,
              onTap: () => setState(() => _ready = false),
              leading: const Icon(Icons.notifications_off_outlined),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Text(
                "I'm not ready to practice right now",
                style: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 17,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (_ready == false)
              Text(
                "Fair enough\nFinish setting up now, and start the timer when "
                "it's quiet\nThese minutes only count if you're actually here "
                'for them',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textDim,
                  height: 1.4,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// --- Step: years of experience (exact) -------------------------------------

class YearsStep extends StatefulWidget {
  const YearsStep({
    super.key,
    required this.onDone,
    this.buttonLabel = 'Continue',
    this.lead = "Be precise, it's the diagnosis your roadmap is built from",
  });

  final String lead;

  /// "Continue" when a goal step follows, the finishing label when it is the
  /// last question (instruments without a roadmap yet).
  final String buttonLabel;

  final ValueChanged<int> onDone;

  @override
  State<YearsStep> createState() => _YearsStepState();
}

class _YearsStepState extends State<YearsStep> {
  static const _maxYear = 25; // shown as "25+"
  // Index = years played; 0 is "less than a year", which a beginner needs and
  // the wheel used to lack. Opens on 1 so there is a year above it too.
  int _year = 1;
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: 1);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _label(int year) => switch (year) {
    0 => '< 1 year',
    1 => '1 year',
    _ when year >= _maxYear => '$_maxYear+ years',
    _ => '$year years',
  };

  String get _big => switch (_year) {
    0 => '<1',
    _ when _year >= _maxYear => '$_maxYear+',
    _ => '$_year',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StepScaffold(
      title: 'How long have you been playing?',
      lead: widget.lead,
      buttonLabel: widget.buttonLabel,
      onContinue: () => widget.onDone(_year),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // The answer, big, the way the collage shows a single number.
          Expanded(
            child: ColorBlock(
              color: AppColors.violetDeep,
              radius: 30,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'PLAYING',
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 12,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _big,
                      style: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 96,
                        height: 0.95,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    _year == 1 ? 'year' : 'years',
                    style: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 128,
            // Tall enough to show seven years at once: crossing the range
            // should take a flick or two, not a gesture per year.
            height: 308,
            child: GlassCard(
              radius: 26,
              padding: EdgeInsets.zero,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Selection highlight band.
                  Container(
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  ListWheelScrollView.useDelegate(
                    controller: _controller,
                    itemExtent: 44,
                    perspective: 0.004,
                    // A wheel that curves too hard hides the far years and
                    // makes the whole thing feel shorter than it is.
                    diameterRatio: 2.2,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: (i) => setState(() => _year = i),
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: _maxYear + 1,
                      builder: (context, i) {
                        final year = i;
                        final selected = year == _year;
                        // A wheel only answers to a drag, but a list of
                        // numbers invites a tap, so tapping a visible year
                        // scrolls to it instead of doing nothing.
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _controller.animateToItem(
                            i,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          ),
                          child: Center(
                            child: Text(
                              _label(year),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: selected ? Colors.white : Colors.white38,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Step: goal (maps to a roadmap cluster) --------------------------------

class GoalStep extends StatefulWidget {
  const GoalStep({super.key, required this.onDone});

  final ValueChanged<String> onDone; // goal id

  @override
  State<GoalStep> createState() => _GoalStepState();
}

class _GoalStepState extends State<GoalStep> {
  String? _goalId;

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      title: 'What do you want to improve?',
      lead: "We'll build your path around this and adjust it to your years",
      buttonLabel: 'Build my path',
      onContinue: _goalId == null ? null : () => widget.onDone(_goalId!),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, goal) in kBassGoals.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ChoiceCard(
                  color: _goalColors[i % _goalColors.length],
                  selected: _goalId == goal.id,
                  onTap: () => setState(() => _goalId = goal.id),
                  leading: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: _goalId == goal.id
                          ? AppColors.inkOn(_goalColors[i % _goalColors.length])
                          : _goalColors[i % _goalColors.length],
                    ),
                  ),
                  child: Text(
                    goal.label,
                    style: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
