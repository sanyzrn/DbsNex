part of 'nex_services.dart';

/// What went wrong, short enough to show: the kind of error and, for the
/// ones Nex throws itself, its own fixed wording ("Unsafe media blob") —
/// never a path or anything read from a note.
String _describeFolderBackupFailure(Object error) {
  final message = switch (error) {
    FormatException(:final message) => message,
    StateError(:final message) => message,
    _ => '',
  };
  final short = message.length > 60 ? message.substring(0, 60) : message;
  return short.isEmpty
      ? '${error.runtimeType}'
      : '${error.runtimeType}: $short';
}

/// The automatic copy to a chosen folder (W1.6).
extension NexFolderBackup on NexServices {
  /// Copies an encrypted complete backup into the folder the person chose,
  /// at most once a day unless [force]d. Returns whether a copy landed.
  ///
  /// The complete-backup format, with the recovery code chosen when the
  /// folder was: the library with its media, settings and service keys —
  /// never the private vault, which only ever leaves in a backup made by
  /// hand. A failure is recorded for Settings to show, and never thrown.
  Future<bool> backupToFolderIfDue({bool force = false}) async {
    final uri = _preferences.backupFolderUri;
    if (uri == null) return false;
    final last = _preferences.backupFolderLastAt;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < NexServices.backupFolderInterval) {
      return false;
    }
    String? output;
    try {
      // Nothing to keep yet: the first copy belongs to the first note.
      if (!force &&
          (await worker.timeline(limit: 1)).isEmpty &&
          await worker.setAsideCount() == 0) {
        return false;
      }
      final key = await _preferences.backupFolderKey();
      if (key == null) {
        await _preferences.markBackupFolderFailed(NexBackupFolderFailure.code);
        return false;
      }
      if (!await backupFolder.reachable(uri)) {
        await _preferences.markBackupFolderFailed(
          NexBackupFolderFailure.access,
        );
        return false;
      }
      try {
        output = await exportFullBackup(
          key,
          includeModel: false,
          reuseFresh: true,
          encryptLibrary: true,
        );
      } catch (error) {
        unawaited(
          NexServices.noteDiagnostic(
            'folder backup: ${_describeFolderBackupFailure(error)}',
          ),
        );
        await _preferences.markBackupFolderFailed(
          NexBackupFolderFailure.backup,
          detail: _describeFolderBackupFailure(error),
        );
        return false;
      }
      final problem = await backupFolder.copy(
        uri,
        output,
        nexAutoBackupName(DateTime.now()),
      );
      if (problem == null) {
        await _preferences.markBackupFolderCopied();
        return true;
      }
      unawaited(NexServices.noteDiagnostic('folder backup copy: $problem'));
      await _preferences.markBackupFolderFailed(
        NexBackupFolderFailure.write,
        detail: problem,
      );
      return false;
    } catch (error) {
      unawaited(
        NexServices.noteDiagnostic(
          'folder backup failed: ${_describeFolderBackupFailure(error)}',
        ),
      );
      await _preferences.markBackupFolderFailed(
        NexBackupFolderFailure.backup,
        detail: _describeFolderBackupFailure(error),
      );
      return false;
    } finally {
      if (output != null) {
        try {
          await File(output).delete();
        } catch (_) {}
      }
    }
  }
}
