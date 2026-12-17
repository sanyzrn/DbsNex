part of '../settings_sheet.dart';

/// The backup row's count, asked for once per visit.
///
/// The sheet rebuilds on every preference write — the whole `_groups` tree
/// is built again — and a `FutureBuilder` inline in that build started a
/// fresh `listBackups()` directory read each time. The future lives in the
/// state here, so the count is read when the sheet opens and survives every
/// rebuild under it.
class _BackupCountRow extends StatefulWidget {
  const _BackupCountRow({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<_BackupCountRow> createState() => _BackupCountRowState();
}

class _BackupCountRowState extends State<_BackupCountRow> {
  late Future<List<File>> _backups;

  @override
  void initState() {
    super.initState();
    _backups = widget.services.listBackups();
  }

  Future<void> _open() async {
    await Navigator.push(
      context,
      NexPageRoute<void>(
        builder: (_) => BackupScreen(
          services: widget.services,
          preferences: widget.preferences,
        ),
      ),
    );
    // A backup made or deleted on that page changes the count under this row.
    if (!mounted) return;
    setState(() {
      _backups = widget.services.listBackups();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<File>>(
      future: _backups,
      builder: (context, snapshot) => _Row(
        icon: Icons.import_export,
        title: l10n.exportTitle,
        value: l10n.backupCount(snapshot.data?.length ?? 0),
        onTap: () => unawaited(_open()),
      ),
    );
  }
}

class _TextSyncRow extends StatelessWidget {
  const _TextSyncRow({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([preferences, services.textSyncStatus]),
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        final status = services.textSyncStatus.value;
        final label = !services.textSyncConnected
            ? l10n.textSyncOff
            : switch (status.phase) {
                TextSyncPhase.syncing => l10n.textSyncSyncingShort,
                TextSyncPhase.offline => l10n.textSyncOfflineShort,
                TextSyncPhase.pairingRequired => l10n.textSyncExpiredShort,
                TextSyncPhase.failed => l10n.textSyncFailedShort,
                TextSyncPhase.idle =>
                  status.pending
                      ? l10n.textSyncPendingShort
                      : l10n.textSyncConnected,
              };
        return _Row(
          icon: Icons.sync,
          title: l10n.textSyncTitle,
          value: label,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) =>
                  TextSyncScreen(services: services, preferences: preferences),
            ),
          ),
        );
      },
    );
  }
}
