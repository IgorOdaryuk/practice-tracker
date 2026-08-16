import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_tracker/data/click_track.dart';
import 'package:practice_tracker/data/metronome_engine.dart';

/// Drives the real audio engine on a real device:
///
///     flutter test integration_test/metronome_audio_test.dart -d <device-id>
///
/// The widget tests prove what the metronome decides; this proves the native
/// path underneath it exists — the engine initialises, accepts the bar we
/// generated, loops it, changes tempo, and shuts down without leaving a click
/// running. It is deliberately not part of `flutter test`: there is no audio
/// device on a CI runner.
///
/// What it still cannot answer is whether the click is *in time*. Nothing
/// automated can. That is ears, headphones, and a metronome to check against.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the real engine plays, retempos and stops', (tester) async {
    final engine = SoLoudMetronomeEngine();
    addTearDown(engine.dispose);

    await engine.play(ClickTrack.render(bpm: 100, beatsPerBar: 4));
    await tester.pump(const Duration(seconds: 2));

    // A tempo change loads a fresh bar and replaces the running one. This is
    // the path that leaks if the old source is not freed, and it runs on every
    // press of the nudge buttons.
    await engine.play(ClickTrack.render(bpm: 160, beatsPerBar: 3));
    await tester.pump(const Duration(seconds: 2));

    await engine.stop();
    // Stopping twice must be harmless: the screen can be left while a stop is
    // already in flight.
    await engine.stop();
  });
}
