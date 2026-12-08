import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'adjust_sheet.dart';
import 'detail_widgets.dart';
import 'dues.dart';
import 'editor.dart';
import 'editor_widgets.dart';
import 'model.dart';
import 'payment_sheet.dart';
import 'privacy.dart';
import 'repository.dart';
import 'statement_editor.dart';
import 'strings.dart';
import 'widgets.dart';

class InstallmentDetailPage extends StatefulWidget {
  const InstallmentDetailPage({
    super.key,
    required this.store,
    required this.kind,
    required this.id,
    this.now,
  });
  final NexModuleStore store;
  final String kind, id;
  final DateTime? now;
  @override
  State<InstallmentDetailPage> createState() => _InstallmentDetailPageState();
}

class _InstallmentDetailPageState extends State<InstallmentDetailPage> {
  late final _repo = InstallmentRepository(widget.store);
  late final DateTime _today = widget.now ?? DateTime.now();
  InstalmentRecord? _record;
  bool _loading = true, _failed = false;
  StreamSubscription<void>? _changes;
  Set<int> _days = {0, 2};
  bool _remind = false, _remindDeadline = false, _privateAlert = false;
  bool _ownsDebt = false;

  @override
  void initState() {
    super.initState();
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final body = await widget.store.get(widget.kind, widget.id);
      if (!mounted) return;
      if (body == null) {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }
      final record = InstalmentRecord(widget.id, widget.kind, body);
      final debts = record.kind == 'purchase'
          ? InstallmentDues([
              record,
              for (final statement in await widget.store.list('statement'))
                InstalmentRecord.fromRecord(statement),
            ])
          : InstallmentDues([record]);
      final ownsDebt = debts.counted.contains(record);
      if (!mounted) return;
      final days = record.raw['reminderDays'];
      setState(() {
        _record = record;
        _remind = record.remind;
        _remindDeadline = record.remindDeadline;
        _privateAlert = record.privateAlert;
        _ownsDebt = ownsDebt;
        if (days is List) {
          _days = {
            for (final d in days)
              if (d is int) d,
          };
        }
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  AppLocalizations get _l10n => AppLocalizations.of(context);

  Future<void> _afterWrite(InstalmentRecord updated, String message) async {
    if (!mounted) return;
    setState(() => _record = updated);
    nexShowBanner(context, message: installmentsStrings(context, message));
    if (!_repo.lastReminderOk) {
      nexShowBanner(
        context,
        message: installmentsStrings(context, 'reminderFailed'),
        kind: NexBannerKind.failed,
      );
    }
  }

  Future<void> _pay(String rowId) async {
    final record = _record;
    if (record == null) return;
    final standing = record.standing(rowId, _today);
    final draft = await showPaymentSheet(
      context,
      remaining: standing.remaining,
      available: standing.remaining - standing.pending,
      unit: record.unit,
      today: _today,
    );
    if (draft == null || !mounted) return;
    try {
      final updated = await _repo.addEvent(
        record,
        InstalmentEvent(
          id: widget.store.newId(),
          rowId: rowId,
          kind: draft.unmatched ? 'unmatchedPayment' : 'payment',
          day: draft.day,
          amountRial: draft.amountRial,
          pending: draft.pending || draft.unmatched,
          note: draft.note,
          receiptRef: draft.receiptRef,
        ),
        l10n: _l10n,
      );
      await _afterWrite(
        updated,
        draft.unmatched ? 'unmatchedSaved' : 'paymentSaved',
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'paymentFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _adjust(String rowId) async {
    final record = _record;
    if (record == null) return;
    final standing = record.standing(rowId, _today);
    final draft = await showAdjustSheet(
      context,
      unit: record.unit,
      due: standing.due,
      deadline: standing.deadline,
      today: _today,
    );
    if (draft == null || !mounted) return;
    try {
      final updated = await _repo.addEvent(
        record,
        InstalmentEvent(
          id: widget.store.newId(),
          rowId: rowId,
          kind: draft.kind,
          day: draft.day,
          amountRial: draft.amountRial,
          pending: draft.pending,
          note: draft.note,
          newDue: draft.newDue,
          newDeadline: draft.newDue == null
              ? null
              : draft.newDeadline == null
              ? ''
              : instalmentDayKey(draft.newDeadline!),
        ),
        l10n: _l10n,
      );
      await _afterWrite(updated, 'adjustmentSaved');
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'adjustmentFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _confirm(String eventId) async {
    final record = _record;
    if (record == null) return;
    try {
      final updated = await _repo.confirmPending(record, eventId, l10n: _l10n);
      await _afterWrite(updated, 'paymentSaved');
    } catch (error) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(
            context,
            error is InstallmentFailure && error.code == 'overpay'
                ? 'unmatchedStillOpen'
                : 'paymentFailed',
          ),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _discard(String eventId) async {
    final record = _record;
    if (record == null) return;
    try {
      final updated = await _repo.discardPending(record, eventId, l10n: _l10n);
      await _afterWrite(updated, 'paymentSaved');
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'paymentFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _reverse(String eventId) async {
    final record = _record;
    if (record == null) return;
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(installmentsStrings(context, 'reverseConfirm')),
        content: NexDialogBody(
          child: Text(installmentsStrings(context, 'reverseBody')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('installments-reverse-ok'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(installmentsStrings(context, 'reverse')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final updated = await _repo.voidEvent(record, eventId, l10n: _l10n);
      await _afterWrite(updated, 'adjustmentSaved');
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'adjustmentFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  List<int>? _sortedDays(Set<int>? days) {
    if (days == null) return null;
    final list = days.isEmpty ? <int>{0} : days;
    return list.toList()..sort();
  }

  Future<void> _saveReminder({
    bool? remind,
    Set<int>? days,
    bool? deadline,
    bool? privateAlert,
  }) async {
    final record = _record;
    if (record == null || !_ownsDebt) return;
    final next = InstalmentRecord(record.id, record.kind, {
      ...record.raw,
      'remind': ?remind,
      'reminderDays': ?_sortedDays(days),
      'remindDeadline': ?deadline,
      'privateAlert': ?privateAlert,
    });
    try {
      final updated = await _repo.save(next, expected: record.raw, l10n: _l10n);
      await _afterWrite(updated, 'reminderSet');
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'reminderFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _edit() async {
    final record = _record;
    if (record == null) return;
    await Navigator.of(context).push<void>(
      NexPageRoute(
        builder: (_) => instalmentPrivateRoute(
          context,
          record.isStatement
              ? StatementEditor(store: widget.store, existing: record)
              : InstallmentEditor(
                  store: widget.store,
                  existing: record,
                  ownsDebt: _ownsDebt,
                  now: _today,
                ),
        ),
      ),
    );
    unawaited(_load());
  }

  Future<void> _archive() async {
    final record = _record;
    if (record == null) return;
    try {
      final updated = await _repo.archive(
        record,
        !record.archived,
        l10n: _l10n,
      );
      await _afterWrite(
        updated,
        record.archived ? 'restoredDone' : 'archivedDone',
      );
    } catch (error) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(
            context,
            error is InstallmentFailure && error.code == 'archiveOpen'
                ? 'archiveOpen'
                : 'writeFailed',
          ),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _delete() async {
    final record = _record;
    if (record == null) return;
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(installmentsStrings(context, 'deleteTitle')),
        content: NexDialogBody(
          child: Text(installmentsStrings(context, 'deleteBody')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('installments-delete-ok'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(installmentsStrings(context, 'delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final l10n = _l10n;
      final raw = await _repo.delete(record, l10n: l10n);
      if (!mounted) return;
      final messenger = NexBannerHost.of(context);
      final undoMessage = installmentsStrings(context, 'deleteUndo');
      final undoLabel = installmentsStrings(context, 'undo');
      final reminderFailed = installmentsStrings(context, 'reminderFailed');
      final reminderOk = _repo.lastReminderOk;
      final undoFailed = installmentsStrings(context, 'undoFailed');
      Navigator.of(context).pop();
      messenger?.show(
        message: reminderOk ? undoMessage : '$undoMessage $reminderFailed',
        kind: reminderOk ? NexBannerKind.done : NexBannerKind.failed,
        actionLabel: undoLabel,
        onAction: () async {
          try {
            await _repo.restore(record.kind, record.id, raw, l10n: l10n);
            if (!_repo.lastReminderOk) {
              messenger.show(
                message: reminderFailed,
                kind: NexBannerKind.failed,
              );
            }
          } catch (_) {
            messenger.show(message: undoFailed, kind: NexBannerKind.failed);
          }
        },
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'writeFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    final record = _record;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_failed || record == null) {
      return Scaffold(
        appBar: NexAppBar(title: Text(s(context, 'detail'))),
        body: NexEmptyState(
          icon: Icons.refresh,
          message: s(context, 'readError'),
          action: TextButton(
            onPressed: _load,
            child: Text(s(context, 'retry')),
          ),
        ),
      );
    }
    if (!record.valid) {
      return Scaffold(
        appBar: NexAppBar(title: Text(s(context, 'detail'))),
        body: NexEmptyState(
          icon: Icons.error_outline,
          message: s(context, 'invalidRecord'),
        ),
      );
    }
    final standings = record.standings(_today);
    final remaining = record.remainingOn(_today);
    final next = standings
        .where((s) => s.remaining > BigInt.zero && !s.cancelled)
        .firstOrNull;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(
          record.title.isEmpty
              ? instalmentProviderLabel(context, record)
              : record.title,
        ),
        actions: [
          const InstallmentPrivacyButton(),
          IconButton(
            key: const ValueKey('installments-edit'),
            tooltip: s(context, 'editSchedule'),
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined),
          ),
          NexPopupMenuButton<String>(
            tooltip: s(context, 'more'),
            onSelected: (value) {
              if (value == 'archive') _archive();
              if (value == 'delete') _delete();
            },
            itemBuilder: (_) => [
              nexMenuItem(
                value: 'archive',
                icon: record.archived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
                label: s(context, record.archived ? 'restore' : 'archive'),
              ),
              nexMenuItem(
                value: 'delete',
                icon: Icons.delete_outline,
                label: s(context, 'delete'),
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.xl + nexBottomInset(context),
        ),
        children: [
          NexPanel(
            child: Padding(
              padding: const EdgeInsets.all(NexSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.credit_score_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          record.title.isEmpty
                              ? instalmentProviderLabel(context, record)
                              : record.title,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (record.archived)
                        Text(
                          s(context, 'archivedBadge'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Text(
                    instalmentProviderLabel(context, record),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  Text(
                    s(context, 'remaining'),
                    style: theme.textTheme.labelMedium,
                  ),
                  Text(
                    instalmentMoney(context, remaining, record.unit),
                    style: theme.textTheme.headlineSmall,
                  ),
                  if (record.kind == 'purchase' && !_ownsDebt)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.sm),
                      child: Text(
                        s(context, 'notCounted'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (record.isStatement)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.sm),
                      child: Text(
                        s(
                          context,
                          record.mode == 'debt'
                              ? 'debtStatement'
                              : 'reconcileOnly',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (record.text('receiptRef').trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.sm),
                      child: Text(
                        '${s(context, 'receiptRef')}: ${record.text('receiptRef')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  if (record.archived)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.sm),
                      child: Text(
                        s(context, 'archivedHint'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          if (next != null && !record.archived)
            Wrap(
              spacing: NexSpacing.sm,
              children: [
                FilledButton.icon(
                  key: const ValueKey('installments-detail-pay'),
                  onPressed: () => _pay(next.row.id),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s(context, 'recordPayment')),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('installments-detail-adjust'),
                  onPressed: () => _adjust(next.row.id),
                  icon: const Icon(Icons.tune_outlined),
                  label: Text(s(context, 'adjust')),
                ),
              ],
            ),
          const SizedBox(height: NexSpacing.md),
          NexShelfHeading(
            icon: Icons.view_list_outlined,
            title: s(context, 'scheduleTitle'),
          ),
          for (final (index, standing) in standings.indexed)
            DetailRowTile(
              key: ValueKey('installments-detail-row-${standing.row.id}'),
              record: record,
              standing: standing,
              index: index,
              onPay: () => _pay(standing.row.id),
              onAdjust: () => _adjust(standing.row.id),
              onConfirm: _confirm,
              onDiscard: _discard,
            ),
          const SizedBox(height: NexSpacing.md),
          if (_ownsDebt)
            InstallmentReminderFields(
              remind: _remind,
              days: _days,
              remindDeadline: _remindDeadline,
              privateAlert: _privateAlert,
              onChanged: () {},
              onRemind: (v) {
                setState(() => _remind = v);
                unawaited(_saveReminder(remind: v));
              },
              onDays: (v) {
                setState(() => _days = v);
                unawaited(_saveReminder(days: v));
              },
              onDeadline: (v) {
                setState(() => _remindDeadline = v);
                unawaited(_saveReminder(deadline: v));
              },
              onPrivate: (v) {
                setState(() => _privateAlert = v);
                unawaited(_saveReminder(privateAlert: v));
              },
            )
          else if (record.valid)
            Text(
              s(
                context,
                record.isStatement
                    ? 'remindersReconcileOnly'
                    : 'remindersLinkedPurchase',
              ),
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: NexSpacing.md),
          NexShelfHeading(icon: Icons.history, title: s(context, 'history')),
          if (record.events.isEmpty) Text(s(context, 'noHistory')),
          for (final event in record.events.reversed)
            DetailEventTile(
              key: ValueKey('installments-event-${event.id}'),
              record: record,
              event: event,
              onReverse: () => _reverse(event.id),
            ),
        ],
      ),
    );
  }
}
