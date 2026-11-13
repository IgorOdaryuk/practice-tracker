import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/review_prompt.dart';
import 'package:practice_tracker/models/exercise.dart';
import 'package:practice_tracker/viewmodels/timer_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int requests;
  late bool available;

  ReviewPrompt prompt() => ReviewPrompt(
        isAvailable: () async => available,
        request: () async => requests++,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests = 0;
    available = true;
  });

  test('asks on the third saved session, not before', () async {
    final p = prompt();
    expect(await p.sessionSaved(), isFalse);
    expect(await p.sessionSaved(), isFalse);
    expect(requests, 0);
    expect(await p.sessionSaved(), isTrue);
    expect(requests, 1);
  });

  test('asks only once, even across restarts', () async {
    for (var i = 0; i < 3; i++) {
      await prompt().sessionSaved();
    }
    for (var i = 0; i < 5; i++) {
      expect(await prompt().sessionSaved(), isFalse);
    }
    expect(requests, 1);
  });

  test('waits for the next save when the store sheet is unavailable', () async {
    final p = prompt();
    available = false;
    for (var i = 0; i < 3; i++) {
      expect(await p.sessionSaved(), isFalse);
    }
    available = true;
    expect(await p.sessionSaved(), isTrue);
    expect(requests, 1);
  });

  test('a failing store call never throws', () async {
    final p = ReviewPrompt(
      isAvailable: () async => throw Exception('no plugin'),
      request: () async => requests++,
    );
    for (var i = 0; i < 4; i++) {
      expect(await p.sessionSaved(), isFalse);
    }
    expect(requests, 0);
  });

  test('saving sessions through the timer counts toward the prompt', () async {
    var now = DateTime(2026, 11, 13, 10);
    final timer = TimerViewModel(
      FakePracticeRepository(),
      reviewPrompt: prompt(),
      now: () => now,
    );
    final exercise = kExercises.first;
    for (var i = 0; i < 3; i++) {
      timer.selectExercise(exercise);
      timer.start();
      now = now.add(const Duration(minutes: 5));
      timer.stop();
      expect(await timer.save(''), isNotNull);
      timer.reset();
      await pumpEventQueue();
    }
    expect(requests, 1);
  });
}
