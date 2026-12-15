import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'model.dart';
import 'payment_sheet.dart';
import 'repository.dart';
import 'strings.dart';
import 'widgets.dart';

/// The one path that records a payment, from the dashboard, the hero or a
/// record page: open the sheet for the chosen row, save the event, and offer
/// Undo on the notice so a mistyped amount never needs a trip through the
/// history. Returns the saved record, or null when the person closed the
/// sheet or the write failed.
Future<InstalmentRecord?> recordInstalmentPayment(
  BuildContext context, {
  required NexModuleStore store,
  required InstalmentRecord record,
  required String rowId,
  required DateTime today,
}) async {
  final index = record.rows.indexWhere((row) => row.id == rowId);
  if (index < 0) return null;
  final standing = record.standing(rowId, today);
  if (standing.cancelled || standing.remaining <= BigInt.zero) return null;
  final draft = await showPaymentSheet(
    context,
    remaining: standing.remaining,
    available: standing.remaining - standing.pending,
    unit: record.unit,
    today: today,
    title: record.title.trim().isEmpty
        ? instalmentProviderLabel(context, record)
        : record.title.trim(),
    index: index,
    count: record.rows.length,
    due: standing.due,
  );
  if (draft == null || !context.mounted) return null;
  return _savePayment(
    context,
    store: store,
    record: record,
    rowId: rowId,
    amountRial: draft.amountRial,
    day: draft.day,
    note: draft.note,
    receiptRef: draft.receiptRef,
    pending: draft.pending || draft.unmatched,
    unmatched: draft.unmatched,
  );
}

/// Records a correction for an entry already in the history. The old entry
/// stays and is reversed; the corrected one is added beside it, in the same
/// write, so the balance never shows a half-applied correction.
Future<InstalmentRecord?> correctInstalmentPayment(
  BuildContext context, {
  required NexModuleStore store,
  required InstalmentRecord record,
  required InstalmentEvent event,
  required DateTime today,
}) async {
  final row = record.row(event.rowId);
  if (row == null) return null;
  final index = record.rows.indexWhere((item) => item.id == event.rowId);
  final standing = record.standing(event.rowId, today);
  // The corrected amount may be the old one plus whatever is still open:
  // the entry being replaced is removed first.
  final reopened = standing.remaining + (event.amountRial ?? BigInt.zero);
  final available = reopened - standing.pending;
  final draft = await showPaymentSheet(
    context,
    remaining: reopened,
    available: available,
    unit: record.unit,
    today: today,
    title: record.title.trim().isEmpty
        ? instalmentProviderLabel(context, record)
        : record.title.trim(),
    index: index < 0 ? null : index,
    count: record.rows.length,
    due: standing.due,
    correcting: true,
    prefill: PaymentPrefill(
      amountRial: event.amountRial ?? row.amountRial,
      day: event.day ?? today,
      note: event.note,
      receiptRef: event.receiptRef,
      pending: false,
    ),
  );
  if (draft == null || !context.mounted) return null;
  final repo = InstallmentRepository(store);
  final banners = NexBannerHost.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    final updated = await repo.correctPayment(
      record,
      event.id,
      amountRial: draft.amountRial,
      day: draft.day,
      note: draft.note,
      receiptRef: draft.receiptRef,
      pending: draft.pending,
      l10n: l10n,
    );
    _report(
      banners,
      l10n,
      done: 'correctedSaved',
      failed: 'correctedFailed',
      reminderOk: repo.lastReminderOk,
    );
    if (banners == null && context.mounted) {
      nexShowBanner(
        context,
        message: installmentsStrings(context, 'correctedSaved'),
        kind: NexBannerKind.done,
      );
    }
    return updated;
  } catch (_) {
    _report(
      banners,
      l10n,
      done: null,
      failed: 'correctedFailed',
      reminderOk: true,
    );
    if (banners == null && context.mounted) {
      nexShowBanner(
        context,
        message: installmentsStrings(context, 'correctedFailed'),
        kind: NexBannerKind.failed,
      );
    }
    return null;
  }
}

Future<InstalmentRecord?> _savePayment(
  BuildContext context, {
  required NexModuleStore store,
  required InstalmentRecord record,
  required String rowId,
  required BigInt amountRial,
  required DateTime day,
  required String note,
  required String receiptRef,
  required bool pending,
  required bool unmatched,
}) async {
  final repo = InstallmentRepository(store);
  final banners = NexBannerHost.of(context);
  final l10n = AppLocalizations.of(context);
  final eventId = store.newId();
  try {
    final updated = await repo.addEvent(
      record,
      InstalmentEvent(
        id: eventId,
        rowId: rowId,
        kind: unmatched ? 'unmatchedPayment' : 'payment',
        day: day,
        amountRial: amountRial,
        pending: pending,
        note: note,
        receiptRef: receiptRef,
      ),
      l10n: l10n,
    );
    if (banners != null) {
      final undo = installmentsStrings.text(l10n, 'undo');
      banners.show(
        message: installmentsStrings.text(
          l10n,
          unmatched ? 'unmatchedSaved' : 'paymentSaved',
        ),
        kind: NexBannerKind.done,
        actionLabel: undo,
        onAction: () async {
          try {
            await repo.voidEvent(updated, eventId, l10n: l10n);
            final ok = repo.lastReminderOk;
            banners.show(
              message: installmentsStrings.text(l10n, 'paymentUndone'),
              kind: ok ? NexBannerKind.done : NexBannerKind.failed,
            );
            if (!ok) {
              banners.show(
                message: installmentsStrings.text(l10n, 'reminderFailed'),
                kind: NexBannerKind.failed,
              );
            }
          } catch (_) {
            banners.show(
              message: installmentsStrings.text(l10n, 'undoFailed'),
              kind: NexBannerKind.failed,
            );
          }
        },
      );
      if (!repo.lastReminderOk) {
        banners.show(
          message: installmentsStrings.text(l10n, 'reminderFailed'),
          kind: NexBannerKind.failed,
        );
      }
    } else if (context.mounted) {
      nexShowBanner(
        context,
        message: installmentsStrings(
          context,
          unmatched ? 'unmatchedSaved' : 'paymentSaved',
        ),
        kind: NexBannerKind.done,
      );
    }
    return updated;
  } catch (_) {
    if (banners != null) {
      banners.show(
        message: installmentsStrings.text(l10n, 'paymentFailed'),
        kind: NexBannerKind.failed,
      );
    } else if (context.mounted) {
      nexShowBanner(
        context,
        message: installmentsStrings(context, 'paymentFailed'),
        kind: NexBannerKind.failed,
      );
    }
    return null;
  }
}

void _report(
  NexBannerHost? banners,
  AppLocalizations l10n, {
  required String? done,
  required String failed,
  required bool reminderOk,
}) {
  banners?.show(
    message: installmentsStrings.text(l10n, done ?? failed),
    kind: done == null
        ? NexBannerKind.failed
        : reminderOk
        ? NexBannerKind.done
        : NexBannerKind.failed,
  );
  if (done != null && !reminderOk) {
    banners?.show(
      message: installmentsStrings.text(l10n, 'reminderFailed'),
      kind: NexBannerKind.failed,
    );
  }
}
