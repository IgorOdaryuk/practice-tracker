import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_service.dart';

/// Where a backup goes on the way out and comes from on the way in.
///
/// Split off from [BackupService] for the same reason [PurchaseBackend] is split
/// off from the paywall: the share sheet and the file picker are native dialogs
/// that no test can drive, so everything worth testing lives on the other side
/// of this line.
abstract interface class BackupTransport {
  /// Hands [contents] to the OS under [fileName].
  ///
  /// Returns false when the user closed the sheet without choosing anywhere to
  /// put it — that is a cancel, not a failure, and must not be reported as a
  /// backup that was made.
  Future<bool> send({required String fileName, required String contents});

  /// Asks the user for a file and returns its text, or null if they cancelled.
  Future<String?> receive();
}

class FileBackupTransport implements BackupTransport {
  /// Guard against a picked video or photo library being pulled into memory.
  /// A backup of ten years of practice is well under a megabyte.
  static const int _maxReadableBytes = 25 * 1024 * 1024;

  @override
  Future<bool> send({
    required String fileName,
    required String contents,
  }) async {
    // The share sheet takes a file on disk, so the JSON is staged in the app's
    // own temp directory first. The copy that matters is the one the user picks
    // a home for; this one is left for the OS to reclaim rather than deleted on
    // the spot, because the receiving app may still be reading it when share()
    // returns. The name carries the date, so at most one stays per day.
    final staged = File('${Directory.systemTemp.path}/$fileName');
    await staged.writeAsString(contents, flush: true);

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(staged.path, mimeType: 'application/json')],
        fileNameOverrides: [fileName],
        subject: fileName,
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  @override
  Future<String?> receive() async {
    // Deliberately unfiltered. Restricting the picker to .json greys out the
    // very file we told the user to keep whenever the app it came back through
    // relabelled it, and a locked-out picker is worse than a clear message
    // after the fact — the content is validated anyway.
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Choose your backup file',
    );
    if (picked == null) return null;

    if (await picked.length() > _maxReadableBytes) {
      throw const BackupFormatException(
        "That file is far too large to be a backup — check you've picked the "
        'right one.',
      );
    }

    final bytes = await picked.readAsBytes();
    try {
      return utf8.decode(bytes);
    } on FormatException {
      // Not text at all: a photo, a video, an archive.
      throw const BackupFormatException(
        "That file isn't a Practice Tracker backup.",
      );
    }
  }
}
