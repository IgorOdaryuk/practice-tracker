import 'package:flutter/material.dart';

import '../../models/bass_roadmap.dart';
import '../../theme/app_theme.dart';

/// Shared scaffold for an onboarding step: a heading, a lead paragraph, the
/// step's body, and a primary button pinned to the bottom.
class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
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
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            lead,
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 28),
          Expanded(child: child),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onContinue,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}

/// A selectable pill used for time and goal choices.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.centered = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? AppColors.violetDeep.withValues(alpha: 0.35)
          : AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.violet : AppColors.cardBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: theme.textTheme.bodyLarge?.copyWith(
              // One weight either way: a bolder selected label widened the
              // pill and knocked the time grid out of its columns.
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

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
    return _StepScaffold(
      title: 'How much time can you dedicate to practice each day?',
      // No roadmap promise here: only bass has one so far.
      lead: 'Even 20–30 focused minutes a day builds real skill. Pick what you '
          'can honestly keep — this is your daily streak goal.',
      buttonLabel: 'Continue',
      onContinue: _minutes == null ? null : () => widget.onDone(_minutes!),
      // A fixed three-column grid so the rows line up.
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
                    child: _ChoicePill(
                      label: '$m min',
                      selected: _minutes == m,
                      centered: true,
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
    return _StepScaffold(
      title: "Let's lock in your focus",
      lead: 'Progress depends entirely on focus — the app only counts, it '
          "can't concentrate for you. Be honest about right now.",
      // "Not ready" no longer locks the funnel: the answer is honest either
      // way, and a disabled button with no way back was a dead end.
      buttonLabel: _ready == false ? 'Continue anyway' : "I'm ready",
      onContinue: _ready == null ? null : widget.onReady,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ChoiceRow(
            label: "I'm in a quiet place and ready to begin",
            selected: _ready == true,
            onTap: () => setState(() => _ready = true),
          ),
          const SizedBox(height: 12),
          _ChoiceRow(
            label: "I'm not ready to practice right now",
            selected: _ready == false,
            onTap: () => setState(() => _ready = false),
          ),
          const SizedBox(height: 20),
          if (_ready == false)
            Text(
              "Fair enough. Finish setting up now, and start the timer when "
              "it's quiet — these minutes only count if you're actually here "
              'for them.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: Colors.white70, height: 1.4),
            ),
        ],
      ),
    );
  }
}

/// One of two mutually exclusive answers — tapping selects it immediately.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? AppColors.violetDeep.withValues(alpha: 0.3) : AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.violet : AppColors.cardBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color: selected ? AppColors.violet : Colors.white38,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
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
    this.lead = "Be precise — it's the diagnosis your roadmap is built from.",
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _StepScaffold(
      title: 'How long have you been playing?',
      lead: widget.lead,
      buttonLabel: widget.buttonLabel,
      onContinue: () => widget.onDone(_year),
      child: Center(
        child: SizedBox(
          // Tall enough to show seven years at once: crossing the range should
          // take a flick or two, not a gesture per year.
          height: 308,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Selection highlight band.
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.violetDeep.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.violet),
                ),
              ),
              ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: 44,
                perspective: 0.004,
                // A wheel that curves too hard hides the far years and makes
                // the whole thing feel shorter than it is.
                diameterRatio: 2.2,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (i) => setState(() => _year = i),
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: _maxYear + 1,
                  builder: (context, i) {
                    final year = i;
                    final selected = year == _year;
                    // A wheel only answers to a drag, but a list of numbers
                    // invites a tap — so tapping a visible year scrolls to it
                    // instead of doing nothing.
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
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: selected ? Colors.white : Colors.white38,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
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
    return _StepScaffold(
      title: 'What do you want to improve?',
      lead: "We'll build your path around this — and adjust it to your years.",
      buttonLabel: 'Build my path',
      onContinue: _goalId == null ? null : () => widget.onDone(_goalId!),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final goal in kBassGoals)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ChoicePill(
                  label: goal.label,
                  selected: _goalId == goal.id,
                  onTap: () => setState(() => _goalId = goal.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
