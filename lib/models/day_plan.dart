/// One line of a day's plan: an exercise and the minutes given to it.
class PlanItem {
  const PlanItem({required this.exerciseId, required this.minutes});

  final String exerciseId;
  final int minutes;

  Map<String, Object?> toMap() => {
    'exerciseId': exerciseId,
    'minutes': minutes,
  };

  static PlanItem? fromMap(Object? entry) {
    if (entry is! Map) return null;
    final id = entry['exerciseId'];
    final minutes = entry['minutes'];
    if (id is! String || id.isEmpty) return null;
    if (minutes is! int || minutes < 1 || minutes > maxItemMinutes) return null;
    return PlanItem(exerciseId: id, minutes: minutes);
  }

  /// No single item may swallow more than a long session's worth.
  static const int maxItemMinutes = 12 * 60;
}

/// What someone means to practise today, and — the point of the whole thing —
/// no more than that.
///
/// The failure this prevents is the familiar one: six items written down for a
/// day that holds two, the first two half-finished, and the rest a standing
/// reminder of falling short. A list like that stops being a plan and becomes a
/// reason to give up.
///
/// So the plan has a hard ceiling: the daily goal the user already committed
/// to. A plan that cannot be overfilled cannot disappoint. Everything here is
/// arithmetic on purpose — the rule is the feature, and it has to be provable.
class DayPlan {
  const DayPlan({required this.date, required this.items});

  /// Midnight of the day this plan is for.
  final DateTime date;

  final List<PlanItem> items;

  static DayPlan empty(DateTime date) =>
      DayPlan(date: _midnight(date), items: const []);

  /// How many of the budget's minutes are already spoken for.
  int get plannedMinutes =>
      items.fold<int>(0, (sum, item) => sum + item.minutes);

  /// What is left of a [budgetMinutes] budget. Never negative.
  int remaining(int budgetMinutes) {
    final left = budgetMinutes - plannedMinutes;
    return left < 0 ? 0 : left;
  }

  bool get isEmpty => items.isEmpty;

  /// Adds an exercise, or lengthens it if it is already on the list.
  ///
  /// Returns null when it will not fit. Refusing outright rather than silently
  /// trimming is deliberate: being told "there is no room" is information, and
  /// quietly getting eight minutes when you asked for fifteen is the app lying
  /// about your own day.
  DayPlan? add({
    required String exerciseId,
    required int minutes,
    required int budgetMinutes,
  }) {
    if (minutes < 1 || exerciseId.isEmpty) return null;
    if (minutes > remaining(budgetMinutes)) return null;

    final at = items.indexWhere((item) => item.exerciseId == exerciseId);
    final next = [...items];
    if (at == -1) {
      next.add(PlanItem(exerciseId: exerciseId, minutes: minutes));
    } else {
      next[at] = PlanItem(
        exerciseId: exerciseId,
        minutes: next[at].minutes + minutes,
      );
    }
    return DayPlan(date: date, items: next);
  }

  /// Swaps one line for another exercise and length, in place. Null when the
  /// new length does not fit, or the exercise is already on another line.
  DayPlan? replaceAt(
    int index, {
    required String exerciseId,
    required int minutes,
    required int budgetMinutes,
  }) {
    if (index < 0 || index >= items.length) return null;
    if (minutes < 1 || exerciseId.isEmpty) return null;
    final others = plannedMinutes - items[index].minutes;
    if (others + minutes > budgetMinutes) return null;
    for (var i = 0; i < items.length; i++) {
      if (i != index && items[i].exerciseId == exerciseId) return null;
    }
    final next = [...items];
    next[index] = PlanItem(exerciseId: exerciseId, minutes: minutes);
    return DayPlan(date: date, items: next);
  }

  DayPlan removeAt(int index) {
    if (index < 0 || index >= items.length) return this;
    return DayPlan(date: date, items: [...items]..removeAt(index));
  }

  /// True when [now] falls on a different day — the plan has expired and today
  /// starts empty rather than inheriting yesterday's good intentions.
  bool isStale(DateTime now) => _midnight(now) != date;

  Map<String, Object?> toMap() => {
    'date': date.millisecondsSinceEpoch,
    'items': [for (final item in items) item.toMap()],
  };

  static DayPlan? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final date = raw['date'];
    if (date is! int || date < 0) return null;
    final items = raw['items'];
    return DayPlan(
      date: _midnight(DateTime.fromMillisecondsSinceEpoch(date)),
      items: items is! List
          ? const []
          : [for (final entry in items) ?PlanItem.fromMap(entry)],
    );
  }

  static DateTime _midnight(DateTime at) => DateTime(at.year, at.month, at.day);
}
