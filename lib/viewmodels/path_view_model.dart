import 'package:flutter/foundation.dart';

import '../data/settings_service.dart';
import '../models/bass_roadmap.dart';

/// Which roadmap stages the user has ticked off, and therefore which one is
/// "now".
///
/// The path itself is a pure function of goal and years; this is the one piece
/// of state layered on top. A stage is marked done by hand — the app has no way
/// of hearing whether you can actually play it — and can be unmarked the same
/// way, so a mis-tap costs nothing.
class PathViewModel extends ChangeNotifier {
  PathViewModel(this._settings) {
    _ready = load();
  }

  final SettingsService _settings;

  Set<String> _done = const {};
  bool _disposed = false;
  late final Future<void> _ready;

  /// So callers — and tests — can wait for the first read instead of racing it.
  Future<void> get ready => _ready;

  bool isDone(String stageId) => _done.contains(stageId);

  /// The first stage not yet ticked off, or null when the whole path is done.
  RoadmapStage? current(List<RoadmapStage> stages) {
    for (final stage in stages) {
      if (!_done.contains(stage.id)) return stage;
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final stored = await _settings.doneStages();
    if (_disposed) return;
    _done = stored;
    _notify();
  }

  /// Flips one stage between done and not done.
  Future<void> toggle(String stageId) async {
    await _ready;
    final next = Set<String>.of(_done);
    if (!next.remove(stageId)) next.add(stageId);
    _done = next;
    _notify();
    await _settings.setDoneStages(next);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
