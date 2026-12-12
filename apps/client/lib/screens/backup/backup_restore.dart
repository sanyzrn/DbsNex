part of '../backup_screen.dart';

extension _BackupRestore on _BackupScreenState {
  Future<void> _restore(File backup) => _guard(() => _confirmRestore(backup));

  Future<void> _confirmRestore(
    File backup, {
    String? name,
    bool full = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (widget.services.textSyncConnected) {
      final openSync = await nexShowDialog<bool>(
        context: context,
        builder: (ctx) => NexAlertDialog(
          title: Text(l10n.backupDisconnectSyncTitle),
          content: NexDialogBody(child: Text(l10n.backupDisconnectSyncBody)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.backupOpenDeviceSync),
            ),
          ],
        ),
      );
      if (openSync == true && mounted) {
        await Navigator.push(
          context,
          NexPageRoute<void>(
            builder: (_) => TextSyncScreen(
              services: widget.services,
              preferences: widget.preferences,
            ),
          ),
        );
      }
      return;
    }
    final missing = full
        ? const <String>[]
        : await _rescueInventory(backup.path);
    if (!mounted) return;
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.restoreBackup),
        content: NexDialogBody(
          child: Text(
            '${full ? l10n.restoreFullBody : l10n.restoreBody}\n\n${name ?? p.basename(backup.path)}'
            '${missing.isEmpty ? '' : '\n\n${l10n.rescueBackupWarning}\n${l10n.rescueBackupMissing(missing.length)}\n${missing.take(10).join('\n')}'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.restore),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      // The restore invalidates the whole service graph; the returned token
      // is the contract that the caller must rebuild it.
      late final RestartRequired result;
      if (!full) {
        result = await widget.services.restoreBackup(backup);
      } else {
        String? keyError;
        var lastKey = '';
        while (true) {
          final key = await _askRecoveryKey(
            errorText: keyError,
            initialValue: lastKey,
          );
          if (!mounted || key == null || key.isEmpty) return;
          lastKey = key;
          try {
            result = await widget.services.restoreFullBackup(
              backup,
              key,
              authorizeVaultRestore: () => AppLockService().authenticate(
                reason: l10n.vaultRestoreAuth,
                biometricOnly: false,
              ),
            );
            break;
          } on FormatException {
            // Wrong recovery code or damaged container before touching live
            // storage: keep the picked Drive copy in cache so the user can
            // fix a typo without re-picking the file.
            if (!mounted) return;
            keyError = l10n.backupWrongRecoveryCode;
          }
        }
      }
      if (!mounted) return;
      final restart = NexRestartScope.of(context).restart;
      if (result.error != null) {
        await nexShowDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => NexAlertDialog(
            title: Text(l10n.restoreBackup),
            content: Text(l10n.restoreFailed(result.error!)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.closeLabel),
              ),
            ],
          ),
        );
      }
      if (mounted) restart();
    } on NewerLibraryException {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: l10n.libraryNewerVersion,
        kind: NexBannerKind.failed,
      );
    } on VaultAuthenticationRequired {
      return;
    } on Object catch (error) {
      unawaited(NexCrashLog.handled('restore', error));
      // The graph is already closed by the time restore touches live files —
      // this session cannot read or write the library anymore either way.
      // Failing silently here was the one path that left a user staring at a
      // screen where every action answered "unavailable" with no reason.
      if (!mounted) return;
      nexShowBanner(
        context,
        message: l10n.restoreFailed(NexServices.describeFailure(error)),
        kind: NexBannerKind.failed,
      );
    }
  }
}
