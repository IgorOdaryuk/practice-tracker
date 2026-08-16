import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/practice_signal.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';

import 'fakes.dart';

/// A planned line ends itself and says so. A drummer asked for exactly this and
/// nothing more: "сообщает сигнал чтобы стоп, приступаем к следующему моменту".
void main() {
  late FakePracticeRepository repository;
  late SilentPracticeSignal signal;
  late DateTime now;

  final exercise = kExercises.first;

  setUp(() {
    repository = FakePracticeRepository();
    signal = SilentPracticeSignal();
    now = DateTime(2026, 8, 16, 19, 0);
  });

  TimerViewModel build() =>
      TimerViewModel(repository, signal: signal, now: () => now);

  TimerViewModel started({Duration? target}) {
    final timer = build()
      ..selectExercise(exercise)
      ..setTarget(target)
      ..start();
    return timer;
  }

  test('an untargeted run keeps going as long as you let it', () async {
    final timer = started();
    now = now.add(const Duration(hours: 2));
    timer.refreshFromClock();

    expect(timer.status, TimerStatus.running);
    expect(signal.chimes, 0);
  });

  test('a targeted run stops itself when the time is up', () async {
    final timer = started(target: const Duration(minutes: 10));

    now = now.add(const Duration(minutes: 10));
    timer.refreshFromClock();

    expect(timer.status, TimerStatus.review);
    expect(timer.hitTarget, isTrue);
    expect(signal.chimes, 1);
  });

  test('it does not stop early', () async {
    final timer = started(target: const Duration(minutes: 10));

    now = now.add(const Duration(minutes: 9, seconds: 59));
    timer.refreshFromClock();

    expect(timer.status, TimerStatus.running);
    expect(signal.chimes, 0);
  });

  test('the time is up even if the app was in the background for it', () async {
    // The ticker is stopped while backgrounded, so nothing was running to
    // notice. Elapsed comes from the clock, so the answer is the same.
    final timer = started(target: const Duration(minutes: 10));
    timer.handleAppPaused();

    now = now.add(const Duration(minutes: 30));
    timer.refreshFromClock();

    expect(timer.status, TimerStatus.review);
    expect(timer.hitTarget, isTrue);
  });

  test('the signal sounds once, not on every check', () async {
    final timer = started(target: const Duration(minutes: 10));

    now = now.add(const Duration(minutes: 15));
    timer.refreshFromClock();
    timer.refreshFromClock();
    timer.refreshFromClock();

    expect(signal.chimes, 1);
  });

  test('the practice is still only saved by the user', () async {
    // The app cannot know whether someone was still playing when the time ran
    // out, so it stops into review and waits — exactly as pressing Stop does.
    final timer = started(target: const Duration(minutes: 10));
    now = now.add(const Duration(minutes: 10));
    timer.refreshFromClock();

    expect(await repository.getSessions(), isEmpty);

    await timer.save('');
    expect(await repository.getSessions(), hasLength(1));
  });

  test('a discarded run does not leave the target armed for the next', () async {
    // Otherwise the next session — planned or not — would be cut short by a
    // finish line nobody set for it.
    final timer = started(target: const Duration(minutes: 10));
    now = now.add(const Duration(minutes: 10));
    timer.refreshFromClock();
    timer.discard();

    expect(timer.target, isNull);
    expect(timer.hitTarget, isFalse);

    timer.start();
    now = now.add(const Duration(minutes: 30));
    timer.refreshFromClock();
    expect(timer.status, TimerStatus.running);
  });

  test('the finish line cannot be moved mid-run', () async {
    final timer = started(target: const Duration(minutes: 10));
    timer.setTarget(const Duration(minutes: 1));

    expect(timer.target, const Duration(minutes: 10));
  });

  test('hitTarget is false for an ordinary Stop', () async {
    final timer = started(target: const Duration(minutes: 10));
    now = now.add(const Duration(minutes: 3));
    timer.stop();

    expect(timer.status, TimerStatus.review);
    expect(timer.hitTarget, isFalse);
    expect(signal.chimes, 0);
  });
}
