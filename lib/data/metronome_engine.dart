import 'package:flutter_soloud/flutter_soloud.dart';

import 'click_track.dart';

/// Plays a rendered bar on a loop.
///
/// A seam, like [PurchaseBackend] and [BackupTransport]: the audio hardware is
/// not something a test can drive, so everything that decides *what* to play
/// lives on the other side of this line and is provable, while this side is
/// deliberately thin enough to read in one go.
abstract interface class MetronomeEngine {
  /// Starts, or replaces what is already playing, with [track] looped.
  Future<void> play(ClickTrack track);

  Future<void> stop();

  /// 0..1. Applies to the next [play] as well as the current sound.
  Future<void> setVolume(double volume);

  Future<void> dispose();
}

class SoLoudMetronomeEngine implements MetronomeEngine {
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
  @override
  Future<void> play(ClickTrack track) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {}
}
