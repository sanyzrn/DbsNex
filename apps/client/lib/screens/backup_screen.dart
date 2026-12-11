import '../platform/crash_reporter.dart';

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_data/nex_data.dart'
    show NexBackupArchive, NewerLibraryException;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import '../platform/export_cache.dart';
import '../platform/full_backup.dart';
import '../platform/app_lock.dart';
import '../platform/sharing.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../platform/os_capture_bridge.dart';
import '../restart_scope.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/nex_banner.dart';
import '../widgets/recovery_code.dart';
import '../widgets/settings_group.dart';
import 'text_sync_screen.dart';

part 'backup/backup_sections.dart';
part 'backup/backup_rescue.dart';

/// Everything about getting the library out of this device, and back in.
///
/// Laid out by what a person wants rather than by file format: first whether
/// they are backed up, with one button to back up now; then what happens on
/// its own; then the restore points on this phone; then the files to keep a
/// copy or move to a new phone. It used to be six blocks of paragraph and
/// button, two "Export and share" and two "Choose a file", for three formats
/// nobody should have to tell apart — the explanations now live in the
/// dialogs and sheets where each choice is made.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  /// Null until the first listing comes back — see the tag manager's own
  /// field. Here the false claim is "No backups", told to someone opening the
  /// one screen that exists to reassure them their data is recoverable.
  List<File>? _backups;
  bool _busy = false;
  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final found = await widget.services.listBackups();
    final metadata = <String, FileStat>{};
    for (final file in found) {
      final stat = file.statSync();
      if (stat.type == FileSystemEntityType.file) metadata[file.path] = stat;
    }
    if (mounted) {
      setState(() {
        _metadata = metadata;
        _backups = found
            .where((file) => metadata.containsKey(file.path))
            .toList();
      });
    }
  }

  Map<String, FileStat> _metadata = {};

  void _say(String message) {
    if (!mounted) return;
    nexShowBanner(context, message: message);
  }

  /// Runs [action], keeping the screen from starting a second one on top of it.
  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportFull() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    final key = FullBackup.newKey();
    var includeModel = false;
    var includeVault = false;
    var retainedKey = false;
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => NexAlertDialog(
          title: Text(l10n.fullBackupTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _android
                      ? l10n.fullBackupAndroidHint
                      : l10n.fullBackupPrivateHint,
                ),
                const SizedBox(height: NexSpacing.md),
                NexRecoveryCode(key),
                CheckboxListTile(
                  value: retainedKey,
                  title: Text(l10n.backupKeySaved),
                  onChanged: (v) => update(() => retainedKey = v ?? false),
                ),
                CheckboxListTile(
                  value: includeModel,
                  title: Text(l10n.backupIncludeModel),
                  onChanged: (v) => update(() => includeModel = v ?? false),
                ),
                CheckboxListTile(
                  value: includeVault,
                  title: Text(l10n.backupIncludeVault),
                  onChanged: (v) => update(() => includeVault = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: retainedKey ? () => Navigator.pop(ctx, true) : null,
              child: Text(_android ? l10n.backupChooseLocation : l10n.export),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      if (includeVault &&
          !await AppLockService().authenticate(
            reason: l10n.vaultAuthReason,
            biometricOnly: false,
          )) {
        return;
      }
      final path = await widget.services.exportFullBackup(
        key,
        includeModel: includeModel,
        includeVault: includeVault,
        encryptLibrary: true,
      );
      if (_android) {
        try {
          if (!mounted) return;
          final outcome = await nexSaveFileToDevice(
            path,
            name: p.basename(path),
            mimeType: 'application/octet-stream',
          );
          if (outcome == SaveOutcome.saved) _say(l10n.backupSavedEncrypted);
          if (outcome == SaveOutcome.failed) _say(l10n.saveToDeviceFailed);
        } finally {
          await _discardFileCopy(path);
        }
      } else if (mounted) {
        await nexSendFileOut(path, mimeType: 'application/octet-stream');
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('backup.share', error));
      _say(l10n.backupFailed);
    }
  });

  /// Picks the folder, shows the recovery code once, and makes the first
  /// copy straight away so the person sees it land.
  Future<void> _chooseFolder() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    final picked = await widget.services.backupFolder.pick();
    if (picked == null || !mounted) return;
    final key =
        await widget.preferences.backupFolderKey() ?? FullBackup.newKey();
    if (!mounted) return;
    if (!await _confirmFolderKey(key)) {
      await widget.services.backupFolder.release(picked.uri);
      return;
    }
    final previous = widget.preferences.backupFolderUri;
    if (previous != null && previous != picked.uri) {
      await widget.services.backupFolder.release(previous);
    }
    await widget.preferences.setBackupFolder(
      uri: picked.uri,
      name: picked.name,
      key: key,
    );
    final copied = await widget.services.backupToFolderIfDue(force: true);
    _say(copied ? l10n.backupFolderCopied : l10n.backupFolderCopyFailed);
  });

  Future<bool> _confirmFolderKey(String key) async {
    final l10n = AppLocalizations.of(context);
    var saved = false;
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => NexAlertDialog(
          title: Text(l10n.backupFolderTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.backupFolderKeyHint),
                const SizedBox(height: 12),
                NexRecoveryCode(key),
                CheckboxListTile(
                  value: saved,
                  title: Text(l10n.backupKeySaved),
                  onChanged: (v) => update(() => saved = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: saved ? () => Navigator.pop(ctx, true) : null,
              child: Text(l10n.backupFolderChoose),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _copyToFolderNow() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    final copied = await widget.services.backupToFolderIfDue(force: true);
    _say(copied ? l10n.backupFolderCopied : l10n.backupFolderCopyFailed);
  });

  /// The code again, behind the same unlock as the vault: it opens every
  /// copy in the folder.
  Future<void> _showFolderKey() async {
    final l10n = AppLocalizations.of(context);
    if (!await AppLockService().authenticate(
      reason: l10n.backupFolderShowKey,
      biometricOnly: false,
    )) {
      return;
    }
    final key = await widget.preferences.backupFolderKey();
    if (key == null || !mounted) return;
    await nexShowDialog<void>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.backupFolderShowKey),
        content: NexRecoveryCode(key),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.closeLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _stopFolder() async {
    final l10n = AppLocalizations.of(context);
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.backupFolderStop),
        content: NexDialogBody(child: Text(l10n.backupFolderStopBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.backupFolderStop),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final uri = widget.preferences.backupFolderUri;
    if (uri != null) await widget.services.backupFolder.release(uri);
    await widget.preferences.clearBackupFolder();
    if (mounted) setState(() {});
  }

  /// The reason the last copy did not land, in words someone can act on.
  /// Older builds recorded no reason; they get the general sentence.
  static String _failure(AppLocalizations l10n, String? recorded) {
    final split = recorded?.indexOf(':') ?? -1;
    final kind = split < 0 ? recorded : recorded!.substring(0, split);
    final detail = split < 0 ? '' : recorded!.substring(split + 1);
    return switch (kind) {
      'code' => l10n.backupFolderFailedCode,
      'access' => l10n.backupFolderFailedAccess,
      'backup' => l10n.backupFolderFailedBackup(detail),
      'write' => l10n.backupFolderFailedWrite(detail),
      _ => l10n.backupFolderFailed,
    };
  }

  Future<String?> _askRecoveryKey({
    String? errorText,
    String initialValue = '',
  }) => nexShowDialog<String>(
    context: context,
    builder: (ctx) =>
        _RecoveryKeyDialog(errorText: errorText, initialValue: initialValue),
  );

  Future<void> _export() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    try {
      final path = await widget.services.exportNow();
      if (!mounted) return;
      // Getting it out of the app is the whole point: a zip sitting in the
      // app's own directory is not a backup a person can keep. On a phone
      // that means the share sheet; on Windows, which has no share sheet
      // worth the name, it means asking where to put it.
      final outcome = await nexSendFileOut(path, mimeType: 'application/zip');
      if (!mounted) return;
      if (outcome == SendOutcome.saved) _say(l10n.exportedTo(path));
    } catch (error) {
      unawaited(NexCrashLog.handled('export.readable', error));
      _say('${l10n.exportFailed} (${NexServices.describeFailure(error)})');
    }
  });

  Future<void> _import(String path) async {
    final l10n = AppLocalizations.of(context);
    try {
      final result = await widget.services.importArchive(path);
      // Said out loud, because the alternative is a silent false promise.
      //
      // An import writes its notes as already-synced — the same call the
      // sync client uses for a note the server just sent it. So they never
      // enter the outbox, the next sync has nothing to push, and the server
      // never learns they exist. Nothing reports this: the import succeeds,
      // sync succeeds, and someone who has just restored their library onto
      // a new phone is told everything is fine while the only copy of it is
      // the phone in their hand.
      //
      // Changing that means re-uploading a whole library on every import and
      // proving it cannot resurrect anything deleted, which is a change to
      // sync semantics and wants a test that reaches it. Until then this at
      // least stops the app from implying a backup it does not have. Shown
      // only when a server is configured — with no sync set up there is
      // nothing to be wrong about.
      final syncing =
          widget.services.textSyncConnected ||
          widget.preferences.syncBaseUrl != null;
      _say(
        syncing
            ? '${l10n.importDone(result.imported, result.skipped)} · '
                  '${l10n.restoredStaysLocal}'
            : l10n.importDone(result.imported, result.skipped),
      );
    } catch (error) {
      unawaited(NexCrashLog.handled('import.data', error));
      _say('${l10n.importFailed} (${NexServices.describeFailure(error)})');
    }
  }

  Future<void> _shareBackup(File backup) => _guard(() async {
    try {
      await nexSendFileOut(
        await widget.services.portableBackup(backup),
        mimeType: 'application/zip',
      );
    } catch (error) {
      unawaited(NexCrashLog.handled('export.portable', error));
      if (mounted) {
        _say(
          '${AppLocalizations.of(context).exportFailed} (${NexServices.describeFailure(error)})',
        );
      }
    }
  });

  Future<void> _deleteBackup(File backup) async {
    final l10n = AppLocalizations.of(context);
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.deleteBackup),
        content: NexDialogBody(child: Text(l10n.deleteBackupBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _guard(() async {
      await widget.services.deleteBackup(backup);
      await _load();
    });
  }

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

  /// The one primary action: a restore point on this phone and, when a
  /// folder is set, a copy there too — what "back up" means to a person.
  Future<void> _backUpEverywhere() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    try {
      await widget.services.backupNow();
      await _load();
    } catch (error) {
      unawaited(NexCrashLog.handled('backup.manual', error));
      _say('${l10n.backupFailed} (${NexServices.describeFailure(error)})');
      return;
    }
    if (widget.preferences.backupFolderUri == null) {
      _say(l10n.backupDone);
      return;
    }
    final copied = await widget.services.backupToFolderIfDue(force: true);
    _say(copied ? l10n.backupDone : l10n.backupFolderCopyFailed);
  });

  /// One picker for every file Nex reads back: a complete backup, a library
  /// backup, or an export. Which one it is decides what happens to it.
  Future<void> _restoreFromFile() => _guard(() async {
    final l10n = AppLocalizations.of(context);
    String? path;
    try {
      final String name;
      if (_android) {
        final file = await OsCaptureBridge.pickFile(backup: true);
        if (file == null) return;
        path = file.path;
        name = file.filename;
      } else {
        final file = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(
              label: 'Nex',
              extensions: ['nexfull', 'nexbak', 'sqlite', 'zip'],
            ),
          ],
        );
        if (file == null) return;
        path = file.path;
        name = file.name;
      }
      if (!mounted) return;
      final extension = p.extension(name).toLowerCase();
      final full = extension == '.nexfull' || await FullBackup.detect(path);
      final readableExport =
          !full && extension == '.zip' && !await NexBackupArchive.detect(path);
      if (!mounted) return;
      if (readableExport) {
        await _import(path);
      } else {
        await _confirmRestore(File(path), name: name, full: full);
      }
    } on PlatformException catch (error) {
      _say(
        error.code == 'backup_storage'
            ? l10n.backupReadStorage
            : l10n.backupReadFailed,
      );
    } catch (error) {
      unawaited(NexCrashLog.handled('restore.pick', error));
      _say(l10n.backupReadFailed);
    } finally {
      if (path != null && _android) await _discardFileCopy(path);
    }
  });

  Future<void> _discardFileCopy(String path) async {
    try {
      await discardPickedCopy(path, await getTemporaryDirectory());
    } catch (_) {
      // Cache cleanup also runs later if this copy could not be removed.
    }
  }

  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final backups = _backups;
    final shown = backups == null || _showAll || backups.length <= 3
        ? backups
        : backups.take(3).toList();
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: NexAppBar(title: Text(l10n.exportTitle)),
        body: ListenableBuilder(
          listenable: widget.preferences,
          builder: (context, _) => ListView(
            padding: EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xl + nexBottomInset(context),
            ),
            children: [
              _status(l10n, theme),
              const SizedBox(height: NexSpacing.lg),
              NexSettingsGroup(
                title: l10n.backupAutoGroup,
                children: [
                  ListTile(
                    leading: const Icon(Icons.phone_android_outlined),
                    title: Text(l10n.backupOnPhone),
                    subtitle: Text(
                      l10n.backupOnPhoneSub(NexServices.localBackupsKept),
                    ),
                  ),
                  if (widget.services.backupFolder.supported)
                    ListTile(
                      leading: const Icon(Icons.drive_folder_upload_outlined),
                      title: Text(l10n.backupFolderTitle),
                      subtitle: _folderLine(l10n, theme),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy ? null : () => unawaited(_openFolder()),
                    ),
                ],
              ),
              NexSettingsGroup(
                title: l10n.backupPointsGroup,
                children: [
                  if (shown == null)
                    const Padding(
                      padding: EdgeInsets.all(NexSpacing.md),
                      child: NexSkeleton(height: 16),
                    )
                  else if (shown.isEmpty)
                    ListTile(title: Text(l10n.backupCount(0)))
                  else ...[
                    for (final backup in shown)
                      ListTile(
                        leading: Icon(
                          _beforeRestore(backup)
                              ? Icons.restore_outlined
                              : Icons.history,
                        ),
                        // Every backup is offered, not only the newest: the
                        // newest one is also the most likely to contain a
                        // mistake just made.
                        title: Text(_stamp(backup)),
                        subtitle: Text(_detail(l10n, backup)),
                        trailing: const Icon(Icons.more_horiz),
                        onTap: _busy
                            ? null
                            : () => unawaited(_openBackup(backup)),
                      ),
                    if (shown.length < backups!.length)
                      ListTile(
                        title: Text(
                          l10n.backupShowAll(backups.length),
                          style: TextStyle(color: theme.colorScheme.primary),
                        ),
                        onTap: () => setState(() => _showAll = true),
                      ),
                  ],
                ],
              ),
              NexSettingsGroup(
                title: l10n.backupManualGroup,
                children: [
                  ListTile(
                    leading: const Icon(Icons.enhanced_encryption_outlined),
                    title: Text(l10n.fullBackupTitle),
                    subtitle: Text(
                      _android ? l10n.fullBackupAndroidSub : l10n.fullBackupSub,
                    ),
                    onTap: _busy ? null : () => unawaited(_exportFull()),
                  ),
                  _rescueRow(l10n),
                  ListTile(
                    leading: const Icon(Icons.ios_share_outlined),
                    title: Text(l10n.exportNotes),
                    subtitle: Text(l10n.exportSub),
                    onTap: _busy ? null : () => unawaited(_export()),
                  ),
                  ListTile(
                    leading: const Icon(Icons.file_open_outlined),
                    title: Text(l10n.restoreFromFile),
                    subtitle: Text(
                      _android
                          ? l10n.restoreAndroidSub
                          : l10n.restoreFromFileSub,
                    ),
                    onTap: _busy ? null : () => unawaited(_restoreFromFile()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Backups are named with a sortable timestamp; show the file's own mtime,
  /// which is the same instant and is already localised by the platform.
  String _stamp(File backup) {
    final at = _metadata[backup.path]?.modified ?? DateTime(1970);
    return nexDisplayDate(
      at,
      solar: widget.preferences.solarCalendar,
      persian: Localizations.localeOf(context).languageCode == 'fa',
      time: true,
    );
  }
}

class _RecoveryKeyDialog extends StatefulWidget {
  const _RecoveryKeyDialog({this.errorText, this.initialValue = ''});

  final String? errorText;
  final String initialValue;

  @override
  State<_RecoveryKeyDialog> createState() => _RecoveryKeyDialogState();
}

class _RecoveryKeyDialogState extends State<_RecoveryKeyDialog> {
  late final _controller = TextEditingController(text: widget.initialValue);
  late String? _error = widget.errorText;
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = l10n.backupRecoveryKeyHint);
      return;
    }
    Navigator.pop(context, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexAlertDialog(
      title: Text(l10n.backupRecoveryKey),
      content: NexDialogBody(
        child: TextField(
          controller: _controller,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          obscureText: _obscure,
          textDirection: TextDirection.ltr,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            helperText: l10n.backupRecoveryKeyHint,
            helperMaxLines: 3,
            errorText: _error,
            errorMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: _obscure ? l10n.backupShowCode : l10n.backupHideCode,
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.restore)),
      ],
    );
  }
}
