/// A short sound that says "that is your time, move on".
///
/// Its own interface rather than a method on the metronome, so the timer does
/// not have to know a metronome exists. One sound, at the end of a planned
/// stretch, and nothing else.
abstract interface class PracticeSignal {
  Future<void> chime();
}

/// Makes no sound. Tests and any build without an audio engine.
class SilentPracticeSignal implements PracticeSignal {
  int chimes = 0;

  @override
  Future<void> chime() async => chimes++;
}
