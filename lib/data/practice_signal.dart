/// A short sound that says "that is your time, move on".
///
/// Its own interface rather than a method on the metronome, so the timer does
/// not have to know a metronome exists. A drummer asked for exactly this and
/// nothing more: *"регулируется время обязательно время что раз не сообщает
/// сигнал чтобы стопы приступаем к следующему моменту"*.
abstract interface class PracticeSignal {
  Future<void> chime();
}

/// Makes no sound. Tests and any build without an audio engine.
class SilentPracticeSignal implements PracticeSignal {
  int chimes = 0;

  @override
  Future<void> chime() async => chimes++;
}
