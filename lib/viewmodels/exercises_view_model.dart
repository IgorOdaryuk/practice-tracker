import 'package:flutter/foundation.dart';

import '../data/settings_service.dart';
import '../models/exercise.dart';
import '../models/instrument.dart';

/// The user's own exercises: add, rename, remove.
class ExercisesViewModel extends ChangeNotifier {
  ExercisesViewModel(this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    _ready = load();
  }

  final SettingsService _settings;
  final DateTime Function() _now;

  List<Exercise> _exercises = const [];
  bool _disposed = false;
  late final Future<void> _ready;

  /// So callers — and tests — can wait for the first read instead of racing it.
  Future<void> get ready => _ready;

  List<Exercise> get exercises => _exercises;

  /// A name this long is a note, not an exercise, and it wrecks every row it
  /// appears in.
  static const int maxNameLength = 40;

  /// How many someone can add.
  ///
  /// Not a technical limit. A picker with eighty entries is a picker nobody
  /// scrolls, and the app's whole argument is that a short honest list beats a
  /// long aspirational one.
  static const int maxCustom = 20;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final stored = await _settings.customExercises();
    final retired = await _settings.retiredExercises();
    if (_disposed) return;
    setRetiredExercises(retired);
    _exercises = stored;
    // Publish to the catalogue the rest of the app reads.
    setCustomExercises(stored);
    _notify();
  }

  /// Adds one. Returns false if the name is empty, a duplicate, or the list is
  /// already full.
  Future<bool> add(String name, Instrument instrument) async {
    await _ready;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > maxNameLength) return false;
    if (_exercises.length >= maxCustom) return false;
    // Case-insensitive: two exercises differing only in capitals are the same
    // exercise entered twice, and the picker would show them as a mistake.
    final exists = _exercises.any(
      (e) => e.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return false;

    final added = Exercise(
      id: newCustomExerciseId(_now()),
      name: trimmed,
      instrument: instrument,
      blurb: '',
    );
    await _replace([..._exercises, added]);
    return true;
  }

  /// Renames one, or moves it to another instrument (aeris 25.12: a typo
  /// meant deleting it and typing it again). The id stays, so its past
  /// sessions, the plan and the streak carry the new name at once.
  /// Returns why it could not be saved, or null when it was.
  Future<String?> rename(String id, String name, Instrument instrument) async {
    await _ready;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Give it a name first';
    if (trimmed.length > maxNameLength) {
      return 'That name is too long\nKeep it under $maxNameLength characters';
    }
    final exists = _exercises.any(
      (e) => e.id != id && e.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return 'You already have one by that name';
    final index = _exercises.indexWhere((e) => e.id == id);
    if (index < 0) return null;
    final old = _exercises[index];
    if (old.name == trimmed && old.instrument == instrument) return null;
    final next = [..._exercises];
    next[index] = Exercise(
      id: old.id,
      name: trimmed,
      instrument: instrument,
      blurb: old.blurb,
    );
    await _replace(next);
    return null;
  }

  /// Removes one.
  ///
  /// Sessions already logged against it are deliberately left alone: they are
  /// time this person actually spent, and deleting them to tidy up a list would
  /// silently rewrite their history and their streak. The session keeps the id,
  /// and the history screen still shows its name.
  Future<void> remove(String id) async {
    await _ready;
    final gone = _exercises.where((e) => e.id == id).toList();
    if (gone.isNotEmpty) {
      final retired = [
        for (final e in retiredExercises)
          if (e.id != id) e,
        ...gone,
      ];
      setRetiredExercises(retired);
      await _settings.setRetiredExercises(retired);
    }
    await _replace([
      for (final e in _exercises)
        if (e.id != id) e,
    ]);
  }

  Future<void> _replace(List<Exercise> next) async {
    _exercises = next;
    setCustomExercises(next);
    _notify();
    await _settings.setCustomExercises(next);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
