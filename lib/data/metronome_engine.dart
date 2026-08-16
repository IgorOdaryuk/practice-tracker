import 'dart:async';

import 'package:flutter_soloud/flutter_soloud.dart';

import 'click_track.dart';
import 'practice_signal.dart';

/// Plays a rendered bar on a loop.
///
/// A seam, like [PurchaseBackend] and [BackupTransport]: the audio hardware is
/// not something a test can drive, so everything that decides *what* to play
/// lives on the other side of this line and is provable, while this side is
/// deliberately thin enough to read in one go.
/// Extends [PracticeSignal] because both come out of the same audio engine, and
/// a single owner keeps them from fighting over it.
abstract interface class MetronomeEngine implements PracticeSignal {
  /// Starts, or replaces what is already playing, with [track] looped.
  Future<void> play(ClickTrack track);

  Future<void> stop();

  /// 0..1. Applies to the next [play] as well as the current sound.
  Future<void> setVolume(double volume);

  Future<void> dispose();
}

/// Also plays the end-of-item signal, because SoLoud is a singleton: two
/// objects each calling init() would fight over one engine. One owner, two
/// interfaces.
class SoLoudMetronomeEngine implements MetronomeEngine, PracticeSignal {
  SoundHandle? _handle;
  AudioSource? _source;
  double _volume = 0.8;
  bool _started = false;

  Future<void> _ensureStarted() async {
    if (_started) return;
    // lowLatency matters here in a way it does not for a media player: the gap
    // between pressing start and hearing the first click is the whole feel of
    // the control.
    await SoLoud.instance.init(sampleRate: 44100, lowLatency: true);
    _started = true;
  }

  @override
  Future<void> play(ClickTrack track) async {
    await _ensureStarted();
    await stop();

    // The path is a cache key inside the engine, not a file on disk. It carries
    // the tempo so that changing the tempo genuinely loads the new bar instead
    // of being handed back the old one.
    _source = await SoLoud.instance.loadMem(
      'metronome-${track.sampleRate}-${track.samples.length}.wav',
      track.toWav(),
    );
    _handle = SoLoud.instance.play(_source!, looping: true, volume: _volume);
  }

  @override
  Future<void> stop() async {
    final handle = _handle;
    if (handle != null) {
      await SoLoud.instance.stop(handle);
      _handle = null;
    }
    final source = _source;
    if (source != null) {
      // Freed explicitly: a new bar is loaded on every tempo change, and
      // leaving the old ones behind would grow without bound over a session of
      // nudging the tempo up.
      await SoLoud.instance.disposeSource(source);
      _source = null;
    }
  }

  /// Three rising notes — distinct from the click, so it is never mistaken for
  /// a downbeat, and short enough not to sit on top of the next thing.
  @override
  Future<void> chime() async {
    await _ensureStarted();
    final tone = ClickTrack.render(
      bpm: 240,
      beatsPerBar: 3,
      accentHz: 880,
      beatHz: 1320,
      clickSeconds: 0.12,
      accentGain: 0.9,
      beatGain: 0.9,
    );
    final source = await SoLoud.instance.loadMem(
      'chime-${tone.samples.length}.wav',
      tone.toWav(),
    );
    // Not looping, and freed once it has had time to sound: a signal that
    // repeats is an alarm, and nobody thanks an app for an alarm.
    SoLoud.instance.play(source, volume: _volume);
    unawaited(Future<void>.delayed(const Duration(seconds: 2), () async {
      await SoLoud.instance.disposeSource(source);
    }));
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    final handle = _handle;
    if (handle != null) SoLoud.instance.setVolume(handle, _volume);
  }

  @override
  Future<void> dispose() async {
    await stop();
    if (_started) {
      SoLoud.instance.deinit();
      _started = false;
    }
  }
}

/// Does nothing, audibly. Used in tests and on any build without an engine, so
/// the screen can be opened and driven without a sound card in the room.
class SilentMetronomeEngine implements MetronomeEngine {
  /// Counted so a test can prove the signal was raised, if silently.
  int chimes = 0;

  @override
  Future<void> chime() async => chimes++;

  @override
  Future<void> play(ClickTrack track) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {}
}
