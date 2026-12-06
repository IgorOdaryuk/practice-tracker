import 'dart:math' as math;
import 'dart:typed_data';

/// Builds one bar of metronome audio as raw samples.
///
/// The reason this exists as pure arithmetic, rather than a timer that plays a
/// sound every so often, is that a timer cannot keep musical time. Dart timers
/// are allowed to fire late, a garbage collection can hold a frame, and the
/// system can throttle an app in the background. Twenty milliseconds of slop is
/// invisible on screen and plainly audible in a click — the metronome "floats",
/// and a musician deletes the app inside a minute.
///
/// The only clock in a phone that does not drift is the audio hardware's own.
/// So a whole bar is rendered up front and handed to the audio engine to loop:
/// from then on the hardware counts the samples and nothing in Dart is involved
/// in timing at all. Changing the tempo means rendering a new bar, which is a
/// few thousand multiplications — nothing.
///
/// Everything here is testable to the sample. What cannot be tested is whether
/// it *sounds* right; that needs ears and a device.
class ClickTrack {
  const ClickTrack({
    required this.samples,
    required this.sampleRate,
    required this.beats,
  });

  /// Mono 32-bit float PCM, one full bar, ready to be looped end to end.
  final Float32List samples;

  final int sampleRate;

  /// Sample offset of each beat within the bar; the first is the accent.
  final List<int> beats;

  /// Slowest and fastest tempi worth offering.
  ///
  /// Below 20 the gap between clicks stops being felt as pulse at all. The top
  /// was 400 until a tester pushed it there and called it silly: 300 is past
  /// any practice tempo and still reads as a click, not a buzz.
  static const int minBpm = 20;
  static const int maxBpm = 300;

  /// Tempo a session saved by an older version may carry, when the top was
  /// 400. Backups keep those: they were really played.
  static const int maxRecordedBpm = 400;

  /// Length of one bar in samples, rounded to the nearest whole sample.
  ///
  /// Rounding here is what makes the loop honest: the bar is one exact number
  /// of samples, so looping it forever accumulates no error whatsoever. The
  /// cost is that the realised tempo can differ from the requested one by a
  /// fraction of a sample per bar — at 44.1 kHz that is under a millionth of a
  /// beat, thousands of times below anything anyone can hear.
  static int barSamples({
    required int bpm,
    required int beatsPerBar,
    required int sampleRate,
  }) {
    _check(bpm: bpm, beatsPerBar: beatsPerBar, sampleRate: sampleRate);
    return ((60.0 / bpm) * beatsPerBar * sampleRate).round();
  }

  /// Renders one bar: an accented click on beat one, plainer clicks after it.
  static ClickTrack render({
    required int bpm,
    int beatsPerBar = 4,
    int sampleRate = 44100,
    double accentHz = 1500,
    double beatHz = 1000,
    double clickSeconds = 0.02,
    double accentGain = 1.0,
    double beatGain = 0.6,
  }) {
    _check(bpm: bpm, beatsPerBar: beatsPerBar, sampleRate: sampleRate);

    final total = barSamples(
      bpm: bpm,
      beatsPerBar: beatsPerBar,
      sampleRate: sampleRate,
    );
    final samples = Float32List(total);
    final beats = <int>[];

    for (var beat = 0; beat < beatsPerBar; beat++) {
      // Position each beat from the bar length rather than by adding a fixed
      // step: adding would let the rounding error of one beat pile onto the
      // next, and the last beat of the bar would sit slightly early.
      final at = (total * beat / beatsPerBar).round();
      beats.add(at);
      _writeClick(
        samples,
        at: at,
        sampleRate: sampleRate,
        frequency: beat == 0 ? accentHz : beatHz,
        gain: beat == 0 ? accentGain : beatGain,
        seconds: clickSeconds,
      );
    }

    return ClickTrack(
      samples: samples,
      sampleRate: sampleRate,
      beats: List.unmodifiable(beats),
    );
  }

  /// The same bar as a WAV file in memory.
  ///
  /// Audio engines take files, not bare numbers, and WAV is the one container
  /// simple enough to write by hand in a few lines — no encoder, no dependency,
  /// no compression to smear the sharp edge of a click.
  ///
  /// 16-bit signed is deliberate over the 32-bit floats used internally: it is
  /// what every engine accepts without conversion, and its noise floor is some
  /// ninety decibels below the click, which is to say inaudible.
  Uint8List toWav() {
    const bitsPerSample = 16;
    const channels = 1;
    final dataBytes = samples.length * 2;
    final bytes = ByteData(44 + dataBytes);

    void tag(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    bytes.setUint32(4, 36 + dataBytes, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM header length
    bytes.setUint16(20, 1, Endian.little); // uncompressed
    bytes.setUint16(22, channels, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(
      28,
      sampleRate * channels * bitsPerSample ~/ 8,
      Endian.little,
    );
    bytes.setUint16(32, channels * bitsPerSample ~/ 8, Endian.little);
    bytes.setUint16(34, bitsPerSample, Endian.little);
    tag(36, 'data');
    bytes.setUint32(40, dataBytes, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      // Scale by 32767, not 32768: the positive side of a signed 16-bit range
      // stops one short, and rounding a full-scale peak up would wrap it to a
      // large negative number — a loud crack exactly on the downbeat.
      final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      bytes.setInt16(44 + i * 2, value, Endian.little);
    }

    return bytes.buffer.asUint8List();
  }

  /// A short tone that dies away fast.
  ///
  /// The decay is the whole trick: a tone that simply stops leaves a click of
  /// its own at the cut — an edge in the waveform the speaker reproduces as a
  /// dirty pop. Fading to silence within the click means the sound ends at zero
  /// and there is nothing to pop.
  ///
  /// The click is deliberately never allowed to run past the end of the buffer:
  /// a tail that wrapped around would land on top of the next bar's downbeat.
  static void _writeClick(
    Float32List into, {
    required int at,
    required int sampleRate,
    required double frequency,
    required double gain,
    required double seconds,
  }) {
    final length = math.min((seconds * sampleRate).round(), into.length - at);
    for (var i = 0; i < length; i++) {
      final t = i / sampleRate;
      final envelope = math.exp(-t / (seconds / 4));
      into[at + i] = (math.sin(2 * math.pi * frequency * t) * envelope * gain)
          .clamp(-1.0, 1.0);
    }
  }

  static void _check({
    required int bpm,
    required int beatsPerBar,
    required int sampleRate,
  }) {
    if (bpm < minBpm || bpm > maxBpm) {
      throw ArgumentError.value(bpm, 'bpm', 'must be $minBpm..$maxBpm');
    }
    if (beatsPerBar < 1 || beatsPerBar > 16) {
      throw ArgumentError.value(beatsPerBar, 'beatsPerBar', 'must be 1..16');
    }
    if (sampleRate <= 0) {
      throw ArgumentError.value(sampleRate, 'sampleRate', 'must be positive');
    }
  }
}
