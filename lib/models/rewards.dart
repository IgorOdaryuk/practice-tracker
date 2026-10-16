/// Gamification: "Beats" are the app's currency, earned by practicing.
///
/// Rate: 10 Beats per minute (i.e. 1 Beat per 6 seconds). Kept as a pure
/// function so it's trivially testable and consistent everywhere.
int beatsFromSeconds(int seconds) => seconds ~/ 6;

/// The Beats reward for practicing [minutes] more minutes — used by the
/// "keep going" nudge when the user tries to stop.
int beatsForExtraMinutes(int minutes) => beatsFromSeconds(minutes * 60);

/// A session this short is teased, not praised. One number for the timer and
/// the session report, so the two never disagree about the same session.
const int teaseUpToSeconds = 300;

/// Which badge a tier wears. The pictures themselves are drawn by the UI
/// (`ui/widgets/reward_glyphs.dart`); the model only names them so the ladder
/// stays plain data without a Flutter import.
enum RewardGlyph { flame, crown, pick, mic, star }

/// A reward the player unlocks by reaching a Beats threshold.
class RewardTier {
  const RewardTier({
    required this.beats,
    required this.name,
    required this.glyph,
  });

  final int beats;
  final String name;
  final RewardGlyph glyph;
}

/// Reward ladder, ascending by cost.
const List<RewardTier> kRewardTiers = [
  RewardTier(beats: 500, name: 'Warm-up Badge', glyph: RewardGlyph.flame),
  RewardTier(beats: 2000, name: 'Consistency Crown', glyph: RewardGlyph.crown),
  RewardTier(beats: 5000, name: 'Groove Master', glyph: RewardGlyph.pick),
  RewardTier(beats: 10000, name: 'Stage Ready', glyph: RewardGlyph.mic),
  RewardTier(beats: 25000, name: 'Virtuoso', glyph: RewardGlyph.star),
];

/// First tier the player hasn't reached yet, or `null` if all are unlocked.
RewardTier? nextTierAfter(int beats) {
  for (final tier in kRewardTiers) {
    if (beats < tier.beats) return tier;
  }
  return null;
}
