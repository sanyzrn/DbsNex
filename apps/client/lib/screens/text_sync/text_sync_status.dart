part of '../text_sync_screen.dart';

extension _TextSyncStatus on _TextSyncScreenState {
  Widget _statusCard(
    BuildContext context, {
    required bool connected,
    required ({TextSyncPhase phase, bool pending, int conflictCopies}) status,
    required DateTime? last,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final scheme = theme.colorScheme;
    final services = widget.services;

    final (
      IconData icon,
      Color color,
      String headline,
      String detail,
    ) = !connected
        ? (
            Icons.phonelink_off_outlined,
            scheme.onSurfaceVariant,
            l10n.textSyncOfflineOnly,
            l10n.textSyncOfflineOnlyDetail,
          )
        : switch (status.phase) {
            TextSyncPhase.idle => (
              Icons.cloud_done_outlined,
              scheme.primary,
              l10n.textSyncConnected,
              status.pending ? l10n.textSyncPending : l10n.textSyncSynced,
            ),
            TextSyncPhase.syncing => (
              Icons.sync,
              scheme.primary,
              l10n.textSyncSyncing,
              l10n.textSyncSyncingDetail,
            ),
            TextSyncPhase.offline => (
              Icons.cloud_off_outlined,
              scheme.onSurfaceVariant,
              l10n.textSyncOffline,
              l10n.textSyncOfflineDetail,
            ),
            TextSyncPhase.pairingRequired => (
              Icons.key_off_outlined,
              scheme.error,
              l10n.textSyncExpired,
              l10n.textSyncExpiredDetail,
            ),
            TextSyncPhase.failed => (
              Icons.error_outline,
              scheme.error,
              l10n.textSyncFailed,
              l10n.textSyncFailedDetail,
            ),
          };

    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_busy || status.phase == TextSyncPhase.syncing) ...[
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: NexSpacing.sm),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 32),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(headline, style: theme.textTheme.titleMedium),
                      const SizedBox(height: NexSpacing.xs),
                      Text(
                        detail,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (connected) ...[
                        const SizedBox(height: NexSpacing.xs),
                        Text(
                          widget.preferences.textSyncPairing!.server.toString(),
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (connected && last != null) ...[
                        const SizedBox(height: NexSpacing.xs),
                        Text(
                          l10n.textSyncLastSuccess(_date(last)),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (connected && status.conflictCopies > 0) ...[
              const SizedBox(height: NexSpacing.md),
              Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(NexRadius.md),
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.content_copy_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.textSyncConflict,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: services.dismissTextSyncConflicts,
                        child: Text(l10n.textSyncOk),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (connected) ...[
              const SizedBox(height: NexSpacing.md),
              if (status.phase == TextSyncPhase.pairingRequired)
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _disconnect(forReconnect: true),
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.textSyncReconnect),
                )
              else
                FilledButton.icon(
                  onPressed: _busy || status.phase == TextSyncPhase.syncing
                      ? null
                      : () => _run(services.syncTextNow),
                  icon: const Icon(Icons.sync),
                  label: Text(l10n.textSyncNow),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
