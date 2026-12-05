import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/models/practice_session.dart';
import 'package:practice_tracker/viewmodels/history_view_model.dart';

import 'fakes.dart';

PracticeSession session(DateTime at, {int seconds = 600}) => PracticeSession(
  exerciseId: 'bass_groove',
  durationSeconds: seconds,
  startedAt: at,
);

void main() {
  test(
    'sessions are ordered newest-first regardless of insert order',
    () async {
      final repo = FakePracticeRepository();
      final vm = HistoryViewModel(repo);
      await vm.load();

      // Add out of chronological order (a back-dated entry after a recent one).
      await vm.add(session(DateTime(2026, 7, 15)));
      await vm.add(session(DateTime(2026, 7, 10))); // back-dated
      await vm.add(session(DateTime(2026, 7, 20)));

      final dates = vm.sessions.map((s) => s.startedAt).toList();
      expect(dates, [
        DateTime(2026, 7, 20),
        DateTime(2026, 7, 15),
        DateTime(2026, 7, 10),
      ]);
    },
  );

  test('add then delete removes exactly that session', () async {
    final repo = FakePracticeRepository();
    final vm = HistoryViewModel(repo);
    await vm.load();

    await vm.add(session(DateTime(2026, 7, 15)));
    await vm.add(session(DateTime(2026, 7, 16)));
    expect(vm.sessions, hasLength(2));

    final target = vm.sessions.firstWhere(
      (s) => s.startedAt == DateTime(2026, 7, 15),
    );
    await vm.delete(target.id!);

    expect(vm.sessions, hasLength(1));
    expect(vm.sessions.single.startedAt, DateTime(2026, 7, 16));
  });

  test('update overwrites a session in place', () async {
    final repo = FakePracticeRepository();
    final vm = HistoryViewModel(repo);
    await vm.load();

    await vm.add(session(DateTime(2026, 7, 15), seconds: 600));
    final original = vm.sessions.single;

    await vm.update(
      original.copyWith(durationSeconds: 1800, note: 'fixed the timing'),
    );

    expect(vm.sessions, hasLength(1));
    expect(vm.sessions.single.id, original.id);
    expect(vm.sessions.single.durationSeconds, 1800);
    expect(vm.sessions.single.note, 'fixed the timing');
  });

  test('isEmpty reflects an empty, loaded history', () async {
    final vm = HistoryViewModel(FakePracticeRepository());
    await vm.load();
    expect(vm.isEmpty, isTrue);

    await vm.add(session(DateTime(2026, 7, 15)));
    expect(vm.isEmpty, isFalse);
  });
}
