import 'package:flutter/foundation.dart';

import '../data/click_track.dart';
import '../data/metronome_engine.dart';
import '../data/settings_service.dart';

/// Tempo, time signature, and whether it is running.
///
/// Deliberately small. A metronome that needs managing while you play is the
/// thing a drummer told us he would not use — so the only things here are the
/// ones you set before you pick up the instrument.
class MetronomeViewModel extends ChangeNotifier {
  MetronomeViewModel(this._engine, this._settings) {
    _restore();
  }

  final MetronomeEngine _engine;
  final SettingsService _settings;

  static const int defaultBpm = 90;

  int _bpm = defaultBpm;
  int _beatsPerBar = 4;
  bool _playing = false;
  Object? _error;

  /// Reading the stored tempo is asynchronous, and someone can open this screen
  /// and turn straight back around before the read lands. Notifying after that
  /// point is an error in debug and a leak of a dead object in release, so
  /// every callback here checks first.
  bool _disposed = false;

  int get bpm => _bpm;
  int get beatsPerBar => _beatsPerBar;
  bool get playing => _playing;
  Object? get error => _error;

  Future<void> _restore() async {
    final bpm = await _settings.metronomeBpm();
    final beats = await _settings.metronomeBeatsPerBar();
    if (_disposed) return;
    // A tempo saved when the top was 400 is brought down, or the engine
    // would refuse to render it.
    _bpm = bpm.clamp(ClickTrack.minBpm, ClickTrack.maxBpm);
    _beatsPerBar = beats;
    _notify();
  }

  /// Notifies unless this object is already gone.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Sets the tempo, clamped to what a metronome is for.
  ///
  /// A running click is restarted with the new bar rather than waiting for the
  /// current one to finish: someone nudging the tempo up is listening for the
  /// change, and a bar of delay reads as the button not working.
  ///
  /// With [restart] off only the number moves: a held + or - steps many times
  /// a second, and restarting the click on every step would stutter. The hold
  /// calls [settle] when the finger lifts.
  Future<void> setBpm(int value, {bool restart = true}) async {
    final clamped = value.clamp(ClickTrack.minBpm, ClickTrack.maxBpm);
    if (clamped == _bpm) return;
    _bpm = clamped;
    _notify();
    await _settings.setMetronomeBpm(_bpm);
    if (_playing && restart) await _restart();
  }

  Future<void> nudge(int by, {bool restart = true}) =>
      setBpm(_bpm + by, restart: restart);

  /// The tempo stopped moving after a hold: the click takes the new tempo.
  Future<void> settle() async {
    if (_playing) await _restart();
  }

  Future<void> setBeatsPerBar(int value) async {
    if (value < 1 || value > 12 || value == _beatsPerBar) return;
    _beatsPerBar = value;
    _notify();
    await _settings.setMetronomeBeatsPerBar(_beatsPerBar);
    if (_playing) await _restart();
  }

  Future<void> toggle() => _playing ? stop() : start();

  Future<void> start() async {
    _error = null;
    // Flip the flag first so a second tap during the load cannot start a second
    // click on top of the first.
    _playing = true;
    _notify();
    try {
      await _engine.play(_render());
    } catch (error) {
      _error = error;
      _playing = false;
    }
    _notify();
  }

  Future<void> stop() async {
    _playing = false;
    _notify();
    try {
      await _engine.stop();
    } catch (error) {
      _error = error;
      _notify();
    }
  }

  Future<void> _restart() async {
    try {
      await _engine.play(_render());
    } catch (error) {
      _error = error;
      _playing = false;
      _notify();
    }
  }

  /// One beat per bar means "no accent": every click is the plain beat sound.
  /// Rendered as a single unaccented beat looped, it is a bare tick at the
  /// tempo — what you want when the music's bar line and the click's disagree.
  ClickTrack _render() => _beatsPerBar == 1
      ? ClickTrack.render(
          bpm: _bpm,
          beatsPerBar: 1,
          accentHz: 1000,
          accentGain: 0.6,
        )
      : ClickTrack.render(bpm: _bpm, beatsPerBar: _beatsPerBar);

  /// Silences the click when the screen goes away or the app is backgrounded.
  ///
  /// Leaving a metronome running behind your back is how an app ends up
  /// clicking in someone's pocket on the bus.
  @override
  void dispose() {
    _disposed = true;
    _engine.dispose();
    super.dispose();
  }
}
