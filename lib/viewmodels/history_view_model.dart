import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/practice_repository.dart';
import '../models/practice_session.dart';

/// Backs the session-history screen: the full list of logged sessions plus the
/// add / edit / delete operations behind manual entry and corrections.
///
/// Mutations re-read from the repository so the list always reflects storage
/// (and so a manually back-dated entry slots into the right chronological spot).
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel(this._repository) {
    unawaited(load());
  }

  final PracticeRepository _repository;

  bool _loading = false;
  Object? _error;
  List<PracticeSession> _sessions = const [];

  bool get loading => _loading;
  Object? get error => _error;
  List<PracticeSession> get sessions => _sessions;
  bool get isEmpty => !_loading && _error == null && _sessions.isEmpty;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final rows = await _repository.getSessions();
      // Newest first. The SQLite repo already orders this way; sorting here
      // keeps the invariant independent of the backing store (e.g. the fake).
      rows.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      _sessions = rows;
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Adds a session (manual back-dated entry). Rethrows on failure so the caller
  /// can surface it; the list is reloaded on success.
  Future<void> add(PracticeSession session) async {
    await _repository.addSession(session);
    await load();
  }

  Future<void> update(PracticeSession session) async {
    await _repository.updateSession(session);
    await load();
  }

  Future<void> delete(int id) async {
    await _repository.deleteSession(id);
    await load();
  }
}
