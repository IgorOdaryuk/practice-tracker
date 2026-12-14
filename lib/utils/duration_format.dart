/// Formatting helpers for [Duration] values shown in the UI.
extension DurationFormat on Duration {
  /// `H:MM` for the live timer, hours and minutes only (no seconds), e.g.
  /// `0:04` or `1:02`.
  String get clock {
    final minutes = inMinutes.remainder(60);
    return '$inHours:${minutes.toString().padLeft(2, '0')}';
  }

  /// Compact human label for lists/totals, no seconds, e.g. `1h 05m`, `12m`,
  /// `<1m`.
  String get compact {
    final hours = inHours;
    final minutes = inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    if (minutes > 0) return '${minutes}m';
    return inSeconds > 0 ? '<1m' : '0m';
  }
}
