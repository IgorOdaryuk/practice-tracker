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

  Future<void> export() => _run(() async {
        final contents = await _service.export();
        final shared = await _transport.send(
          fileName: _service.fileName(),
          contents: contents,
        );
        // A dismissed share sheet leaves nothing saved anywhere. Saying "backed
        // up" here would be the one lie in this feature that costs the user
        // their history.
        return shared
            ? 'Backup saved. Keep it somewhere that outlives this phone.'
            : null;
      });

  /// Returns true when sessions or settings actually changed, so the caller can
  /// reload the screens that show them.
  Future<bool> import() async {
    var changed = false;
    await _run(() async {
      final raw = await _transport.receive();
      if (raw == null) return null; // Cancelled at the picker.
      final result = await _service.import(raw);
      changed = result.imported > 0 || result.settingsRestored;
      return _describe(result);
    });
    return changed;
  }

  String _describe(BackupImportResult result) {
    if (result.imported == 0 && result.duplicates > 0) {
      return 'Everything in that backup was already here — nothing to add.';
    }
    if (result.imported == 0 && result.rejected == 0) {
      return 'That backup had no sessions in it.';
    }
    final parts = <String>[
      '${result.imported} '
          '${result.imported == 1 ? 'session' : 'sessions'} restored',
      if (result.duplicates > 0) '${result.duplicates} already here',
      if (result.rejected > 0) '${result.rejected} unreadable and skipped',
    ];
    return '${parts.join(', ')}.';
  }

  /// Runs [action], keeping the buttons inert meanwhile. A null return means
  /// the user backed out, which leaves the previous message alone rather than
  /// reporting on something that never happened.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    _busy = true;
    _message = null;
    _failed = false;
    notifyListeners();
    try {
      _message = await action();
    } on BackupFormatException catch (error) {
      _message = error.message;
      _failed = true;
    } catch (error) {
      // Anything else is the file system or a native dialog refusing. The user
      // can't act on the detail, but they must not be left thinking it worked.
      _message = "That didn't go through. Try again.";
      _failed = true;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
