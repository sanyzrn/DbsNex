import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'adjust_sheet.dart';
import 'day_clock.dart';
import 'detail_widgets.dart';
import 'dues.dart';
import 'editor.dart';
import 'editor_widgets.dart';
import 'model.dart';
import 'payment_flow.dart';
import 'privacy.dart';
import 'repository.dart';
import 'return_sheet.dart';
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
    this.clock,
  });
  final NexModuleStore store;
  final String kind, id;

  /// A fixed day the page shows facts for. A screen pinned this way keeps
  /// the day it opened with, midnight or not: tests and previews depend on
  /// that determinism.
  final DateTime? now;

  /// The civil-day source the page follows while it stays open. Null in
  /// production, where the phone's local clock is the truth; ignored when
  /// [now] pins the day.
  final DateTime Function()? clock;
  @override
  State<InstallmentDetailPage> createState() => _InstallmentDetailPageState();
}

class _ReminderEdit {
  _ReminderEdit(this.expected, this.value);

  Object? expected;
  final Object? value;
}

class _InstallmentDetailPageState extends State<InstallmentDetailPage>
    with WidgetsBindingObserver {
  late final _repo = InstallmentRepository(widget.store);

  /// The day the page is showing facts for. It turns at local midnight and
  /// on a resume after one — the schedule's status chips, the remaining
  /// figure and the pay and adjust sheets all follow it.
  late DateTime _today;
  late final InstalmentDayClock? _dayClock;
  InstalmentRecord? _record;
  List<InstalmentRecord> _linked = const [];
  InstalmentRecord? _countedStatement;
  bool _loading = true, _failed = false;
  StreamSubscription<void>? _changes;
  int _loadSeq = 0;
  Set<int> _days = {0, 2};
  bool _remind = false, _remindDeadline = false, _privateAlert = false;
  bool _ownsDebt = false;

  final _reminderQueue = <String, _ReminderEdit>{};
  bool _reminderSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.now != null) {
      _dayClock = null;
      _today = widget.now!;
    } else {
      final clock = InstalmentDayClock(
        onDayChanged: _onDayChanged,
        now: widget.clock,
      );
      _dayClock = clock;
      _today = clock.day;
      clock.start();
      WidgetsBinding.instance.addObserver(this);
    }
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    if (_dayClock != null) WidgetsBinding.instance.removeObserver(this);
    _dayClock?.dispose();
    unawaited(_changes?.cancel());
    super.dispose();
  }

  /// Midnight passed, or a resume found a new day: only the calendar day
  /// turns; the record and the person's choices stay as they are.
  void _onDayChanged() {
    if (!mounted) return;
    setState(() => _today = _dayClock!.day);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Resumed the next morning: reread the day. The armed midnight stays
    // armed; a date change alone never reschedules it.
    if (state == AppLifecycleState.resumed) {
      _dayClock?.checkNow();
    }
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    try {
      final body = await widget.store.get(widget.kind, widget.id);
      if (!mounted || seq != _loadSeq) return;
      if (body == null) {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }
      final record = InstalmentRecord(widget.id, widget.kind, body);
      final debts = InstallmentDues([
        record,
        if (record.kind == 'purchase')
          for (final statement in await widget.store.list('statement'))
            InstalmentRecord.fromRecord(statement),
      ]);
      final ownsDebt = debts.counted.contains(record);
      final countedStatement = record.kind == 'purchase' && !ownsDebt
          ? debts.counted
                .where(
                  (statement) =>
                      statement.linkedPurchaseIds.contains(record.id),
                )
                .firstOrNull
          : null;
      // A counted statement keeps its purchases as details. They are one tap
      // away from the statement that includes them.
      final linkIds = record.isStatement
          ? record.linkedPurchaseIds
          : const <String>[];
      List<InstalmentRecord> linked = const [];
      if (linkIds.isNotEmpty) {
        final purchases = {
          for (final row in await widget.store.list('purchase'))
            row.id: InstalmentRecord.fromRecord(row),
        };
        linked = [
          for (final id in linkIds)
            if (purchases[id] != null) purchases[id]!,
        ];
      }
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _record = record;
        _linked = linked;
        _countedStatement = countedStatement;
        _ownsDebt = ownsDebt;
        _showReminderValues();
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _showReminderValues() {
    final record = _record;
    if (record == null) return;
    _remind = _reminderQueue['remind']?.value as bool? ?? record.remind;
    _remindDeadline =
        _reminderQueue['remindDeadline']?.value as bool? ??
        record.remindDeadline;
    _privateAlert =
        _reminderQueue['privateAlert']?.value as bool? ?? record.privateAlert;
    final days =
        _reminderQueue['reminderDays']?.value ?? record.raw['reminderDays'];
    _days = days is List ? days.whereType<int>().toSet() : {0, 2};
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
    final updated = await recordInstalmentPayment(
      context,
      store: widget.store,
      record: record,
      rowId: rowId,
      today: _today,
    );
    if (!mounted || updated == null) return;
    setState(() => _record = updated);
  }

  /// Fixes a confirmed payment: the old entry is reversed and the corrected
  /// one is added beside it, in one write, so the history stays complete.
  Future<void> _correctPayment(InstalmentEvent event) async {
    final record = _record;
    if (record == null) return;
    final updated = await correctInstalmentPayment(
      context,
      store: widget.store,
      record: record,
      event: event,
      today: _today,
    );
    if (!mounted || updated == null) return;
    setState(() => _record = updated);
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

  Future<void> _recordReturn() async {
    final record = _record;
    if (record == null) return;
    final draft = await showInstallmentReturnSheet(
      context,
      record: record,
      today: _today,
      ownsDebt: _ownsDebt,
    );
    if (draft == null || !mounted) return;
    try {
      final updated = await _repo.recordReturn(
        record,
        day: draft.day,
        cancelOpen: draft.cancelOpen,
        rowId: draft.rowId,
        reduction: draft.reduction,
        received: draft.received,
        l10n: _l10n,
      );
      await _afterWrite(updated, 'returnSaved');
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        InstallmentFailure(code: 'conflict') => 'validationConflict',
        InstallmentFailure(code: 'returnOnStatement') => 'returnOnStatement',
        _ => 'returnFailed',
      };
      nexShowBanner(
        context,
        message: installmentsStrings(context, message),
        kind: NexBannerKind.failed,
      );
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

  List<int> _sortedDays(Set<int> days) {
    final list = days.isEmpty ? <int>{0} : days;
    return list.toList()..sort();
  }

  void _queueReminder(String key, Object value) {
    final record = _record;
    if (record == null || !_ownsDebt) return;
    final previous = _reminderQueue[key];
    setState(() {
      _reminderQueue[key] = _ReminderEdit(
        previous == null ? record.raw[key] : previous.expected,
        value,
      );
      _showReminderValues();
    });
    if (_reminderSaving) return;
    _reminderSaving = true;
    unawaited(_flushReminders(record, _l10n, NexBannerHost.of(context)));
  }

  // An accepted edit outlives this route. The drain uses captured dependencies,
  // and mounting only controls whether it can update the detail screen.
  Future<void> _flushReminders(
    InstalmentRecord source,
    AppLocalizations l10n,
    NexBannerHost? banners,
  ) async {
    void notify(String key, {bool failed = false}) => banners?.show(
      message: installmentsStrings.text(l10n, key),
      kind: failed ? NexBannerKind.failed : NexBannerKind.done,
    );

    try {
      while (_reminderQueue.isNotEmpty) {
        final entry = _reminderQueue.entries.first;
        final key = entry.key;
        final edit = entry.value;
        try {
          final updated = await _repo.saveReminderFields(
            source.kind,
            source.id,
            {key: edit.expected},
            {key: edit.value},
            l10n: l10n,
          );
          final latest = _reminderQueue[key];
          if (identical(latest, edit)) {
            _reminderQueue.remove(key);
          } else {
            // The next edit of this field should compare against our own
            // committed value, even if a store notification is still pending.
            latest?.expected = updated.raw[key];
          }

          if (mounted) {
            setState(() {
              final visible = _record;
              if (visible != null &&
                  jsonEncode(visible.raw[key]) == jsonEncode(edit.expected)) {
                _record = InstalmentRecord(visible.id, visible.kind, {
                  ...visible.raw,
                  key: updated.raw[key],
                });
              }
              _showReminderValues();
            });
          }
          if (!_repo.lastReminderOk) {
            notify('reminderFailed', failed: true);
          } else if (mounted && _reminderQueue.isEmpty) {
            notify('reminderSet');
          }
        } catch (error) {
          final conflict =
              error is InstallmentFailure && error.code == 'reminderConflict';
          // An external edit owns this field. Other fields still drain. On
          // storage failure only the attempted choice fails, so a newer
          // choice of the same field can still be tried.
          if (conflict || identical(_reminderQueue[key], edit)) {
            _reminderQueue.remove(key);
          }
          if (mounted) setState(_showReminderValues);
          notify(conflict ? 'validationConflict' : 'writeFailed', failed: true);
        }
      }
    } finally {
      _reminderSaving = false;
      if (mounted) unawaited(_load());
    }
  }

  Future<void> _openRecord(InstalmentRecord record) =>
      Navigator.of(context).push<void>(
        NexPageRoute(
          builder: (_) => instalmentPrivateRoute(
            context,
            InstallmentDetailPage(
              store: widget.store,
              kind: record.kind,
              id: record.id,
              now: widget.now,
              clock: widget.clock,
            ),
          ),
        ),
      );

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
    // The earliest open row, not the first one in the table: a reschedule
    // can move a later row ahead of an earlier one, and the one action on
    // this page must pay what is due first.
    RowStanding? next;
    for (final standing in standings) {
      if (standing.remaining <= BigInt.zero || standing.cancelled) continue;
      if (next == null || standing.due.isBefore(next.due)) next = standing;
    }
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
          DetailSummaryPanel(
            record: record,
            remaining: remaining,
            today: _today,
            ownsDebt: _ownsDebt,
          ),
          const SizedBox(height: NexSpacing.md),
          Wrap(
            spacing: NexSpacing.sm,
            children: [
              if (next case final nextRow? when !record.archived) ...[
                FilledButton.icon(
                  key: const ValueKey('installments-detail-pay'),
                  onPressed: () => _pay(nextRow.row.id),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s(context, 'recordPayment')),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('installments-detail-adjust'),
                  onPressed: () => _adjust(nextRow.row.id),
                  icon: const Icon(Icons.tune_outlined),
                  label: Text(s(context, 'adjust')),
                ),
              ],
              if (record.kind == 'purchase' || _ownsDebt)
                OutlinedButton.icon(
                  key: const ValueKey('installments-record-return'),
                  onPressed: _recordReturn,
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: Text(s(context, 'recordReturn')),
                ),
              if (_countedStatement case final statement?)
                TextButton.icon(
                  onPressed: () => _openRecord(statement),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(s(context, 'returnOpenStatement')),
                ),
            ],
          ),
          if (_linked.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            NexShelfHeading(
              icon: Icons.link_outlined,
              title: s(context, 'linkedDetails'),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              s(context, 'linkedDetailsHint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            for (final purchase in _linked)
              InstallmentRecordTile(
                key: ValueKey('installments-linked-${purchase.id}'),
                record: purchase,
                today: _today,
                onTap: () => _openRecord(purchase),
              ),
          ],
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
              onRemind: (v) => _queueReminder('remind', v),
              onDays: (v) => _queueReminder('reminderDays', _sortedDays(v)),
              onDeadline: (v) => _queueReminder('remindDeadline', v),
              onPrivate: (v) => _queueReminder('privateAlert', v),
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
              onCorrect: event.kind == 'payment' && event.confirmed
                  ? () => _correctPayment(event)
                  : null,
            ),
        ],
      ),
    );
  }
}
