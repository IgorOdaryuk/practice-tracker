/// Decides when the app is allowed to interrupt someone.
///
/// A drummer put the requirement better than any spec: a reminder should land
/// *"каким-то очень жестким звонком"* — once, meaning it — and explicitly not
/// *"как игры всплывают, что они тебя спамят, спамят, и ты в ахуе"*. So the
/// rules here are about restraint, not delivery:
///
///  * at most one a day, at a time the user chose;
///  * nothing today if today's time has already gone by — a late reminder is
///    just noise about a day that is already spent;
///  * nothing today if they have already practised enough. Being nagged to do
///    the thing you just did is how an app teaches you to ignore it.
///
/// Kept separate from the notification plumbing because this is the part worth
/// arguing about, and the only part a test can check.
class ReminderPlan {
  const ReminderPlan._();

  /// How far ahead to schedule.
  ///
  /// Notifications are booked one per day rather than as a repeating rule, so
  /// that a single day can be skipped when its goal is met. That means a finite
  /// horizon, refreshed every time the app runs. A week is comfortably longer
  /// than anyone goes without opening an app they practise with, and short
  /// enough that a change of time takes effect almost immediately.
  static const int horizonDays = 7;

  /// The moments a reminder should fire, soonest first.
  static List<DateTime> occurrences({
    required DateTime now,
    required int hour,
    required int minute,
    required bool goalMetToday,
    int days = horizonDays,
  }) {
    if (hour < 0 || hour > 23) {
      throw ArgumentError.value(hour, 'hour', 'must be 0..23');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError.value(minute, 'minute', 'must be 0..59');
    }

    final out = <DateTime>[];
    for (var day = 0; out.length < days; day++) {
      // Built through the DateTime constructor rather than by adding a
      // Duration: on the day the clocks change, adding 24 hours lands an hour
      // early or late, and a reminder that drifts an hour is a reminder people
      // turn off.
      final at = DateTime(now.year, now.month, now.day + day, hour, minute);
      if (day == 0 && (goalMetToday || !at.isAfter(now))) continue;
      out.add(at);
    }
    return out;
  }
}
