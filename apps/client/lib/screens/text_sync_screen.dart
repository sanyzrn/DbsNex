import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:nex_data/nex_data.dart'
    show TextSyncPairingErrorKind, TextSyncPairingException;
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/recovery_code.dart';
import '../widgets/settings_group.dart';
import 'backup_screen.dart';

part 'text_sync/text_sync_status.dart';

class TextSyncScreen extends StatefulWidget {
  const TextSyncScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<TextSyncScreen> createState() => _TextSyncScreenState();
}

class _TextSyncScreenState extends State<TextSyncScreen> {
  late final _server = TextEditingController(
    text: widget.preferences.textSyncPairing?.server.toString() ?? '',
  );
  final _code = TextEditingController();
  bool _busy = false;
  bool _obscureCode = true;

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _server.addListener(_onInputChanged);
    _code.addListener(_onInputChanged);
    unawaited(widget.services.refreshTextSyncStatus());
  }

  @override
  void dispose() {
    _server.removeListener(_onInputChanged);
    _code.removeListener(_onInputChanged);
    _server.dispose();
    _code.dispose();
    super.dispose();
  }

  String _describeSyncError(Object error) {
    final l10n = AppLocalizations.of(context);
    if (error is FormatException) {
      return l10n.textSyncInvalidServer;
    }
    if (error is TextSyncPairingException) {
      return switch (error.kind) {
        TextSyncPairingErrorKind.invalidServer => l10n.textSyncInvalidServer,
        TextSyncPairingErrorKind.invalidOrExpiredCode =>
          l10n.textSyncInvalidCode,
        TextSyncPairingErrorKind.betaDisabled => l10n.textSyncDisabled,
        TextSyncPairingErrorKind.serverError => l10n.textSyncServerError(
          error.statusCode?.toString() ?? '',
        ),
        TextSyncPairingErrorKind.invalidResponse =>
          l10n.textSyncInvalidResponse,
      };
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return l10n.textSyncUnreachable;
    }
    if (error is StateError) {
      final text = error.message;
      if (text.contains('different sync server')) {
        return l10n.textSyncDifferentServer;
      }
      if (text.contains('cannot join that library')) {
        return l10n.textSyncDifferentLibrary;
      }
    }
    return l10n.textSyncRequestFailed;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: _describeSyncError(error),
        kind: NexBannerKind.failed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pair() => _run(() async {
    try {
      await widget.services.pairTextSync(_server.text, _code.text);
    } finally {
      if (mounted) _code.clear();
    }
  });

  Future<void> _invite() => _run(() async {
    final invite = await widget.services.inviteTextSyncDevice();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final server = widget.preferences.textSyncPairing?.server.toString() ?? '';
    final expiry = _date(invite.expiresAt);
    await nexShowDialog<void>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(l10n.textSyncInvite),
        content: NexDialogBody(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.textSyncInviteInstructions(expiry)),
              const SizedBox(height: NexSpacing.md),
              Text(
                l10n.textSyncServer,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: NexSpacing.xs),
              NexRecoveryCode(server, copyLabel: l10n.textSyncCopyServer),
              const SizedBox(height: NexSpacing.md),
              Text(
                l10n.textSyncOneUseCode,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: NexSpacing.xs),
              NexRecoveryCode(invite.code, copyLabel: l10n.textSyncCopyCode),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.closeLabel),
          ),
        ],
      ),
    );
  });

  Future<void> _disconnect({bool forReconnect = false}) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!forReconnect) {
      final confirm = await nexShowDialog<bool>(
        context: context,
        builder: (context) => NexAlertDialog(
          title: Text(l10n.textSyncDisconnectTitle),
          content: NexDialogBody(child: Text(l10n.textSyncDisconnectBody)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(l10n.textSyncDisconnect),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    await _run(() async {
      final revoked = await widget.services.disconnectTextSync();
      if (!mounted) return;
      if (forReconnect) {
        nexShowBanner(context, message: l10n.textSyncFreshCode);
        return;
      }
      nexShowBanner(
        context,
        message: revoked
            ? l10n.textSyncDisconnected
            : l10n.textSyncRevocationUnconfirmed,
      );
    });
  }

  Future<void> _unlinkServer() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final confirm = await nexShowDialog<bool>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(l10n.textSyncSwitchTitle),
        content: NexDialogBody(child: Text(l10n.textSyncSwitchBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.textSyncSwitch),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _run(() async {
      await widget.services.unlinkTextSyncServer();
      if (!mounted) return;
      _server.clear();
    });
  }

  String _date(DateTime at) => nexDisplayDate(
    at,
    solar: widget.preferences.solarCalendar,
    persian: Localizations.localeOf(context).languageCode == 'fa',
    time: true,
  );

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: NexAppBar(title: Text(l10n.textSyncTitle)),
        body: NexScrollFrame(
          child: ListenableBuilder(
            listenable: Listenable.merge([
              widget.preferences,
              services.textSyncStatus,
            ]),
            builder: (context, _) {
              final connected = services.textSyncConnected;
              final status = services.textSyncStatus.value;
              final last = widget.preferences.textSyncLastSuccess;
              final previous = widget.preferences.textSyncPairing;
              final canPair =
                  !_busy &&
                  !widget.preferences.textSyncPairingUnavailable &&
                  _server.text.trim().isNotEmpty &&
                  _code.text.trim().isNotEmpty;

              return ListView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  NexSpacing.md,
                  NexSpacing.sm,
                  NexSpacing.md,
                  NexSpacing.xl + nexBottomInset(context),
                ),
                children: [
                  _statusCard(
                    context,
                    connected: connected,
                    status: status,
                    last: last,
                  ),
                  const SizedBox(height: NexSpacing.lg),
                  if (connected)
                    NexSettingsGroup(
                      title: l10n.textSyncDevices,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.devices_outlined),
                          title: Text(l10n.textSyncInvite),
                          subtitle: Text(l10n.textSyncInviteHint),
                          enabled:
                              !_busy &&
                              status.phase != TextSyncPhase.pairingRequired,
                          onTap:
                              _busy ||
                                  status.phase == TextSyncPhase.pairingRequired
                              ? null
                              : _invite,
                        ),
                        ListTile(
                          leading: Icon(
                            Icons.link_off_outlined,
                            color: scheme.error,
                          ),
                          title: Text(
                            l10n.textSyncDisconnect,
                            style: TextStyle(color: scheme.error),
                          ),
                          subtitle: Text(l10n.textSyncDisconnectHint),
                          enabled: !_busy,
                          onTap: _busy ? null : () => _disconnect(),
                        ),
                      ],
                    )
                  else
                    NexSettingsGroup(
                      title: l10n.textSyncPair,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(NexSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.textSyncPairHint,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: NexSpacing.md),
                              TextField(
                                controller: _server,
                                textDirection: TextDirection.ltr,
                                keyboardType: TextInputType.url,
                                autocorrect: false,
                                enableSuggestions: false,
                                readOnly: _busy || previous != null,
                                decoration: InputDecoration(
                                  labelText: l10n.textSyncServer,
                                  hintText: l10n.syncServerHint,
                                ),
                              ),
                              if (previous != null) ...[
                                const SizedBox(height: NexSpacing.xs),
                                Text(
                                  l10n.textSyncPreviousServer,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: _busy ? null : _unlinkServer,
                                    child: Text(l10n.textSyncChangeServer),
                                  ),
                                ),
                              ],
                              const SizedBox(height: NexSpacing.md),
                              TextField(
                                controller: _code,
                                textDirection: TextDirection.ltr,
                                autocorrect: false,
                                enableSuggestions: false,
                                enableIMEPersonalizedLearning: false,
                                obscureText: _obscureCode,
                                readOnly: _busy,
                                decoration: InputDecoration(
                                  labelText: l10n.textSyncCode,
                                  suffixIcon: IconButton(
                                    tooltip: _obscureCode
                                        ? l10n.backupShowCode
                                        : l10n.backupHideCode,
                                    icon: Icon(
                                      _obscureCode
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () => setState(
                                      () => _obscureCode = !_obscureCode,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: NexSpacing.md),
                              FilledButton(
                                onPressed: canPair ? _pair : null,
                                child: Text(l10n.textSyncEnable),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  NexSettingsGroup(
                    title: l10n.textSyncIncluded,
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.check_circle_outline,
                          color: scheme.primary,
                        ),
                        title: Text(l10n.textSyncText),
                        subtitle: Text(l10n.textSyncTextDetail),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.label_outline,
                          color: scheme.primary,
                        ),
                        title: Text(l10n.textSyncTags),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.delete_outline,
                          color: scheme.primary,
                        ),
                        title: Text(l10n.textSyncDeletions),
                        subtitle: Text(l10n.textSyncDeletionsDetail),
                      ),
                    ],
                  ),
                  NexSettingsGroup(
                    title: l10n.textSyncExcluded,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.attach_file_outlined),
                        title: Text(l10n.textSyncMedia),
                      ),
                      ListTile(
                        leading: const Icon(Icons.notifications_none_outlined),
                        title: Text(l10n.textSyncReminders),
                      ),
                      ListTile(
                        leading: const Icon(Icons.widgets_outlined),
                        title: Text(l10n.textSyncModules),
                        subtitle: Text(l10n.textSyncModulesDetail),
                      ),
                      ListTile(
                        leading: const Icon(Icons.lock_outline),
                        title: Text(l10n.textSyncPrivate),
                      ),
                      ListTile(
                        leading: const Icon(Icons.restore_from_trash_outlined),
                        title: Text(l10n.textSyncLocalChanges),
                      ),
                    ],
                  ),
                  NexSettingsGroup(
                    title: l10n.textSyncTransfer,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.enhanced_encryption_outlined),
                        title: Text(l10n.exportTitle),
                        subtitle: Text(l10n.textSyncTransferDetail),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy
                            ? null
                            : () => Navigator.push(
                                context,
                                NexPageRoute<void>(
                                  builder: (_) => BackupScreen(
                                    services: services,
                                    preferences: widget.preferences,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
