import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/click_track.dart';

/// The metronome's timing lives or dies on this arithmetic. A click that is
/// late by a fraction of a second is not a rounding detail to a musician — it
/// is the whole product failing.
void main() {
  group('bar length', () {
    test('120 bpm in 4/4 is exactly two seconds of audio', () {
      // Four beats at half a second each. If this number is wrong, every bar
      // after the first is wrong by the same amount, and the error compounds
      // for as long as the loop runs.
      expect(
        ClickTrack.barSamples(bpm: 120, beatsPerBar: 4, sampleRate: 44100),
        2 * 44100,
      );
    });

    test('halving the tempo doubles the bar', () {
      final fast = ClickTrack.barSamples(
        bpm: 120,
        beatsPerBar: 4,
        sampleRate: 44100,
      );
      final slow = ClickTrack.barSamples(
        bpm: 60,
        beatsPerBar: 4,
        sampleRate: 44100,
      );
      expect(slow, fast * 2);
    });

    test(
      'a tempo that does not divide evenly still lands on a whole sample',
      () {
        // 90 bpm at 44.1 kHz is 29400 samples per beat exactly, but 140 is not.
        // The bar must still be an integer, because a loop of fractional length
        // is what makes a metronome drift.
        final bar = ClickTrack.barSamples(
          bpm: 140,
          beatsPerBar: 4,
          sampleRate: 44100,
        );
        expect(bar, (60.0 / 140 * 4 * 44100).round());
      },
    );

    test('refuses tempi outside what a metronome is for', () {
      expect(
        () => ClickTrack.barSamples(bpm: 0, beatsPerBar: 4, sampleRate: 44100),
        throwsArgumentError,
      );
      expect(
        () =>
            ClickTrack.barSamples(bpm: 1000, beatsPerBar: 4, sampleRate: 44100),
        throwsArgumentError,
      );
      expect(
        () =>
            ClickTrack.barSamples(bpm: 120, beatsPerBar: 0, sampleRate: 44100),
        throwsArgumentError,
      );
    });
  });

  group('where the beats land', () {
    test('beats are evenly spaced across the bar', () {
      final track = ClickTrack.render(bpm: 120, beatsPerBar: 4);

      expect(track.samples.length, 88200);
      expect(track.beats, [0, 22050, 44100, 66150]);
    });

    test('the last beat is not dragged late by accumulated rounding', () {
      // Positioning each beat from the bar length, rather than by repeatedly
      // adding a rounded step, is what keeps this true. At a tempo whose beat
      // is not a whole number of samples, adding would push the final beat off.
      const bpm = 140;
      const beatsPerBar = 4;
      final track = ClickTrack.render(bpm: bpm, beatsPerBar: beatsPerBar);
      final bar = track.samples.length;

      for (var beat = 0; beat < beatsPerBar; beat++) {
        expect(track.beats[beat], (bar * beat / beatsPerBar).round());
      }
      // Every gap is within one sample of every other: no beat is early or late
      // by anything a human could detect.
      final gaps = [
        for (var i = 1; i < track.beats.length; i++)
          track.beats[i] - track.beats[i - 1],
      ];
      expect(
        gaps.reduce((a, b) => a > b ? a : b) -
                gaps.reduce((a, b) => a < b ? a : b) <=
            1,
        isTrue,
      );
    });

    test('an odd time signature still divides the bar evenly', () {
      final track = ClickTrack.render(bpm: 120, beatsPerBar: 7);
      expect(track.beats, hasLength(7));
      expect(track.beats.first, 0);
    });
  });

  group('the click itself', () {
    test('beat one is louder than the rest — that is the downbeat', () {
      final track = ClickTrack.render(bpm: 60, beatsPerBar: 4);

      double peakAt(int index) {
        final start = track.beats[index];
        var peak = 0.0;
        for (var i = start; i < start + 400; i++) {
          final v = track.samples[i].abs();
          if (v > peak) peak = v;
        }
        return peak;
      }

      expect(peakAt(0), greaterThan(peakAt(1)));
      expect(peakAt(1), closeTo(peakAt(2), 0.001));
    });

    test('each click decays to silence before the next beat', () {
      // A tone that simply stopped would leave an edge in the waveform, and an
      // edge is a dirty pop through a speaker. It also has to be gone before
      // the next beat, or the clicks smear into each other at fast tempi.
      final track = ClickTrack.render(bpm: 240, beatsPerBar: 4);
      final beatGap = track.beats[1] - track.beats[0];

      expect(track.samples[beatGap - 1].abs(), lessThan(0.001));
    });

    test('nothing overflows the sample range', () {
      // Values outside -1..1 clip, and clipping is audible distortion.
      final track = ClickTrack.render(bpm: 120);
      for (final sample in track.samples) {
        expect(sample.abs(), lessThanOrEqualTo(1.0));
      }
    });

    test('the last click never spills past the end of the bar', () {
      // A tail that ran off the end would wrap around on loop and land on top
      // of the next bar's downbeat.
      final track = ClickTrack.render(bpm: ClickTrack.maxBpm, beatsPerBar: 4);
      expect(track.samples.last.abs(), lessThan(0.001));
    });
  });
}
