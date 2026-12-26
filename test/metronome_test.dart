import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/click_track.dart';
import 'package:practice_tracker/data/metronome_engine.dart';
import 'package:practice_tracker/data/settings_service.dart';
import 'package:practice_tracker/viewmodels/metronome_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what it was asked to play. Everything the metronome decides is
/// checkable this way; only the sound itself is not.
class _RecordingEngine implements MetronomeEngine {
  final List<ClickTrack> played = [];
  int stops = 0;
  int disposals = 0;
  int chimes = 0;
  Object? failWith;

  @override
  Future<void> chime() async => chimes++;

  @override
  Future<void> play(ClickTrack track) async {
    if (failWith != null) throw failWith!;
    played.add(track);
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async => disposals++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingEngine engine;
  late SettingsService settings;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = _RecordingEngine();
    settings = SettingsService();
  });

  MetronomeViewModel build() => MetronomeViewModel(engine, settings);

  test('starts at the tempo it was left at', () async {
    SharedPreferences.setMockInitialValues({
      'metronome_bpm': 132,
      'metronome_beats_per_bar': 3,
    });
    final metronome = build();
    // The restore is asynchronous; let it land.
    await Future<void>.delayed(Duration.zero);

    expect(metronome.bpm, 132);
    expect(metronome.beatsPerBar, 3);
  });

  test('play sends the engine a bar at the chosen tempo', () async {
    final metronome = build();
    await metronome.setBpm(120);
    await metronome.start();

    expect(metronome.playing, isTrue);
    expect(engine.played, hasLength(1));
    expect(engine.played.single.samples.length, 2 * 44100); // 4 beats @120bpm
  });

  test('changing tempo while running restarts with the new bar', () async {
    // Someone nudging the tempo is listening for the change. Waiting for the
    // current bar to finish would read as the button not working.
    final metronome = build();
    await metronome.setBpm(120);
    await metronome.start();
    await metronome.nudge(-60); // 60 bpm: twice as long a bar

    expect(engine.played, hasLength(2));
    expect(engine.played.last.samples.length, 4 * 44100);
  });

  test('changing tempo while stopped does not start playing', () async {
    final metronome = build();
    await metronome.setBpm(140);

    expect(metronome.playing, isFalse);
    expect(engine.played, isEmpty);
  });

  test('the tempo cannot be nudged out of range', () async {
    final metronome = build();
    await metronome.setBpm(ClickTrack.minBpm);
    await metronome.nudge(-50);
    expect(metronome.bpm, ClickTrack.minBpm);

    await metronome.setBpm(ClickTrack.maxBpm);
    await metronome.nudge(50);
    expect(metronome.bpm, ClickTrack.maxBpm);
  });

  test('the top tempo is 300, and a saved 380 comes back as 300', () async {
    expect(ClickTrack.maxBpm, 300);
    await settings.setMetronomeBpm(380);
    final reopened = MetronomeViewModel(engine, SettingsService());
    await Future<void>.delayed(Duration.zero);
    expect(reopened.bpm, 300);
    await reopened.toggle();
    // One beat at 300 bpm is a fifth of a second.
    final track = engine.played.last;
    expect(
      track.beats[1] - track.beats[0],
      (track.sampleRate * 60 / 300).round(),
    );
  });

  test('the tempo survives a restart of the app', () async {
    final metronome = build();
    await metronome.setBpm(96);
    await metronome.setBeatsPerBar(3);

    final reopened = MetronomeViewModel(_RecordingEngine(), SettingsService());
    await Future<void>.delayed(Duration.zero);

    expect(reopened.bpm, 96);
    expect(reopened.beatsPerBar, 3);
  });

  test('toggle stops what it started', () async {
    final metronome = build();
    await metronome.toggle();
    expect(metronome.playing, isTrue);

    await metronome.toggle();
    expect(metronome.playing, isFalse);
    expect(engine.stops, greaterThanOrEqualTo(1));
  });

  test('an engine that refuses leaves the button honest', () async {
    // If the audio engine cannot start, the screen must not sit there claiming
    // to be playing in silence.
    engine.failWith = StateError('no audio device');
    final metronome = build();
    await metronome.start();

    expect(metronome.playing, isFalse);
    expect(metronome.error, isNotNull);
  });

  test('disposing silences the click', () async {
    // Otherwise it clicks away in someone's pocket after they leave the screen.
    final metronome = build();
    await metronome.start();
    metronome.dispose();

    expect(engine.disposals, 1);
  });

  group('the wav handed to the engine', () {
    test('is a valid RIFF/WAVE header describing the samples', () {
      final wav = ClickTrack.render(bpm: 120, beatsPerBar: 4).toWav();

      String tag(int at) => String.fromCharCodes(wav.sublist(at, at + 4));
      int u32(int at) =>
          wav[at] | wav[at + 1] << 8 | wav[at + 2] << 16 | wav[at + 3] << 24;
      int u16(int at) => wav[at] | wav[at + 1] << 8;

      expect(tag(0), 'RIFF');
      expect(tag(8), 'WAVE');
      expect(tag(12), 'fmt ');
      expect(u16(20), 1); // uncompressed PCM
      expect(u16(22), 1); // mono
      expect(u32(24), 44100);
      expect(u16(34), 16); // bits per sample
      expect(tag(36), 'data');
      expect(u32(40), 2 * 44100 * 2); // two seconds of 16-bit mono
      expect(wav.length, 44 + u32(40));
      expect(u32(4), 36 + u32(40));
    });
  });

  test(
    'a held button moves the number and the click follows on release',
    () async {
      final vm = MetronomeViewModel(engine, settings);
      await Future<void>.delayed(Duration.zero);
      await vm.start();
      final before = engine.played.length;
      final from = vm.bpm;
      for (var i = 0; i < 6; i++) {
        await vm.nudge(5, restart: false);
      }
      expect(vm.bpm, from + 30);
      // No restart per step: the click would stutter.
      expect(engine.played.length, before);
      await vm.settle();
      expect(engine.played.length, before + 1);
      expect(
        engine.played.last.samples.length,
        ((60.0 / (from + 30)) * 4 * 44100).round(),
      );
      expect(await settings.metronomeBpm(), from + 30);
    },
  );
}
