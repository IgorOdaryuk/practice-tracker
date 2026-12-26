import 'package:flutter/foundation.dart';

import '../data/backup_service.dart';
import '../data/backup_transport.dart';

/// Drives the backup screen: one job at a time, and one sentence back about how
/// it went.
class BackupViewModel extends ChangeNotifier {
  BackupViewModel(this._service, this._transport);

  final BackupService _service;
  final BackupTransport _transport;

  bool _busy = false;
  String? _message;
  bool _failed = false;

  bool get busy => _busy;

  /// The outcome of the last action, phrased for the user, or null if nothing
  /// has been done yet.
  String? get message => _message;

  /// Whether [message] is a complaint rather than a confirmation.
  bool get failed => _failed;

  Future<void> export() => _run((busy) async {
    final contents = await busy(_service.export);
    final shared = await _transport.send(
      fileName: _service.fileName(),
      contents: contents,
    );
    // A dismissed share sheet leaves nothing saved anywhere. Saying "backed
    // up" here would be the one lie in this feature that costs the user
    // their history.
    return shared
        ? 'Backup saved\nKeep it somewhere other than this phone'
        : null;
  });

  /// Returns true when sessions or settings actually changed, so the caller can
  /// reload the screens that show them.
  Future<bool> import() async {
    var changed = false;
    await _run((busy) async {
      final raw = await _transport.receive();
      if (raw == null) return null; // Cancelled at the picker.
      final result = await busy(() => _service.import(raw));
      changed = result.imported > 0 || result.settingsRestored;
      return _describe(result);
    });
    return changed;
  }

  String _describe(BackupImportResult result) {
    if (result.imported == 0 && result.duplicates > 0) {
      return 'Everything in that backup was already here, nothing to add';
    }
    if (result.imported == 0 && result.rejected == 0) {
      return 'That backup had no sessions in it';
    }
    final parts = <String>[
      '${result.imported} '
          '${result.imported == 1 ? 'session' : 'sessions'} restored',
      if (result.duplicates > 0) '${result.duplicates} already here',
      if (result.rejected > 0) '${result.rejected} unreadable and skipped',
    ];
    return parts.join(', ');
  }

  /// Bumped by every action, so the answer of one the user has moved on from
  /// is dropped rather than shown.
  int _generation = 0;

  /// Runs [action]. The buttons are inert only while [action] does its own
  /// work, wrapped in the `busy` it is handed, never while a native dialog is
  /// up: iOS sometimes never answers for a Files sheet swiped away, and a tester
  /// was left with both buttons greyed out until a restart (26.12). The dialog
  /// covers the buttons while it is open, so nothing can be tapped twice.
  ///
  /// A null return means the user backed out, which leaves the previous
  /// message alone rather than reporting on something that never happened.
  Future<void> _run(
    Future<String?> Function(Future<T> Function<T>(Future<T> Function()) busy)
    action,
  ) async {
    if (_busy) return;
    final generation = ++_generation;
    bool current() => generation == _generation;
    Future<T> busy<T>(Future<T> Function() work) async {
      _busy = true;
      notifyListeners();
      try {
        return await work();
      } finally {
        _busy = false;
        notifyListeners();
      }
    }

    _message = null;
    _failed = false;
    notifyListeners();
    String? message;
    var failed = false;
    try {
      message = await action(busy);
    } on BackupFormatException catch (error) {
      message = error.message;
      failed = true;
    } catch (error) {
      // Anything else is the file system or a native dialog refusing. The user
      // can't act on the detail, but they must not be left thinking it worked.
      message = "That didn't go through\nTry again";
      failed = true;
    }
    if (!current()) return;
    _message = message;
    _failed = failed;
    notifyListeners();
  }
}
