import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'model.dart';
import 'money_format.dart';
import 'irr_unit.dart';
import 'strings.dart';
import 'widgets.dart' show instalmentProviderText;

/// One alarm this row wants: a due-date alarm or a payment-deadline alarm.
typedef InstalmentAlarm = ({String type, int days, DateTime at});

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The alarms a row should have, without touching storage. A deadline on the
/// same day as the due date is merged into the due alarm, not doubled.
List<InstalmentAlarm> instalmentAlarmPlan(
  InstalmentRecord record,
  RowStanding standing,
  DateTime now,
) {
  if (!record.remind ||
      record.archived ||
      standing.remaining <= BigInt.zero ||
      standing.cancelled) {
    return const [];
  }
  final rawDays = record.raw['reminderDays'];
  final days = rawDays is List
      ? [
          for (final d in rawDays)
            if (d is int) d,
        ]
      : const [0, 2];
  final chosen = days.isEmpty ? const [0, 2] : days;
  final due = standing.due;
  final deadline = standing.deadline;
  final result = <InstalmentAlarm>[];
  final dates = <String>{};
  for (final d in chosen) {
    final at = DateTime(due.year, due.month, due.day - d, 9);
    if (at.isAfter(now)) {
      result.add((type: 'due', days: d, at: at));
      dates.add(instalmentDayKey(at));
    }
  }
  if (record.remindDeadline && deadline != null && !_sameDay(deadline, due)) {
    for (final d in chosen) {
      final at = DateTime(deadline.year, deadline.month, deadline.day - d, 9);
      if (at.isAfter(now) && !dates.contains(instalmentDayKey(at))) {
        result.add((type: 'deadline', days: d, at: at));
      }
    }
  }
  return result..sort((a, b) => a.at.compareTo(b.at));
}

String _money(BigInt rial, String unit, AppLocalizations l10n) {
  final persian = l10n.localeName.startsWith('fa');
  final value = int.tryParse(rial.toString());
  if (value == null) return nexTomanText(rial, l10n);
  return formatAmount(value, 'IRR', 0, persian, IrrUnit.fromKey(unit));
}

String instalmentAlarmText(
  InstalmentRecord record,
  RowStanding standing,
  AppLocalizations l10n, {
  required String type,
  required int days,
}) {
  String t(String key, [Map<String, Object?> args = const {}]) =>
      installmentsStrings.text(l10n, key, args);
  // One privacy rule for both alarm types: off keeps every body generic,
  // on shows the provider and the amount — for the due alarms and the
  // deadline alarms alike.
  if (record.privateAlert != true) {
    return t(
      type == 'deadline' ? 'reminderBodyDeadline' : 'reminderBodyPrivate',
    );
  }
  // A custom provider's own name — the one the record was saved with — not
  // a generic "other".
  final provider = instalmentProviderText(record, l10n);
  final amount = _money(standing.remaining, record.unit, l10n);
  if (type == 'deadline') {
    return t('reminderBodyDeadlineDetail', {
      'provider': provider,
      'amount': amount,
    });
  }
  return t('reminderBodyDetail', {'provider': provider, 'amount': amount});
}

// A module write and its alarm reconciliation must stay together, including
// when separate screens or the host's recovery hook are using different stores.
Future<void>? _reminderTail;

Future<T> serializeInstallments<T>(Future<T> Function() action) {
  final pending = _reminderTail;
  final next = pending == null
      ? Future<T>.microtask(action)
      : pending.then((_) => action());
  late final Future<void> tail;

  void clearTail() {
    // An idle queue should not retain a completed future from another zone.
    if (identical(_reminderTail, tail)) _reminderTail = null;
  }

  tail = next.then<void>(
    (_) => clearTail(),
    onError: (Object _, StackTrace _) => clearTail(),
  );
  _reminderTail = tail;
  return next;
}

Future<InstallmentDues> loadInstallmentDues(
  NexModuleStore store, {
  DateTime? today,
}) async => InstallmentDues.fromRecords([
  ...await store.list('purchase'),
  ...await store.list('statement'),
], today: today);

/// Reconcile the module as a whole: a single statement write can change
/// which purchase records own the debt and therefore which alarms may ring.
Future<bool> reconcileInstallmentAlarms(
  NexModuleStore store,
  AppLocalizations l10n, {
  bool upkeep = false,
}) async {
  final debt = await loadInstallmentDues(store);
  final wanted =
      <
        String,
        ({String kind, String id, DateTime at, String title, String body})
      >{};
  final title = installmentsStrings.text(l10n, 'reminderTitle');
  for (var record in debt.counted) {
    // The platform refuses alarms on archived sources. Bringing open debt
    // back into the active list also repairs records from an older backup.
    if (record.archived && record.remainingOn(debt.today) > BigInt.zero) {
      record = InstalmentRecord(record.id, record.kind, {
        ...record.raw,
        'archived': false,
      });
      await store.put(record.kind, record.id, record.toBody());
    }
    for (final standing in record.standings(debt.today)) {
      for (final alarm in instalmentAlarmPlan(record, standing, debt.today)) {
        final key =
            'instalment:${record.kind}:${Uri.encodeComponent(record.id)}:'
            '${Uri.encodeComponent(standing.row.id)}:${alarm.type}:${alarm.days}';
        wanted[key] = (
          kind: record.kind,
          id: record.id,
          at: alarm.at,
          title: title,
          body: instalmentAlarmText(
            record,
            standing,
            l10n,
            type: alarm.type,
            days: alarm.days,
          ),
        );
      }
    }
  }

  var ok = true;
  final current = <String>{};
  for (final stored in await store.list('__reminder')) {
    if (!stored.id.startsWith('instalment:')) continue;
    final next = wanted[stored.id];
    final body = stored.body;
    if (next != null &&
        body['sourceKind'] == next.kind &&
        body['sourceId'] == next.id &&
        body['at'] == next.at.toUtc().toIso8601String() &&
        body['title'] == next.title &&
        body['body'] == next.body &&
        body['repeat'] == null) {
      current.add(stored.id);
    } else if (upkeep) {
      await store.withdrawReminder(stored.id);
    } else {
      await store.clearReminder(stored.id);
    }
  }
  for (final entry in wanted.entries) {
    // The alarm sweep that follows upkeep re-arms already-current records.
    // Putting them again here also rewrites their timestamps on every resume.
    if (current.contains(entry.key)) continue;
    final alarm = entry.value;
    final armed = await store.setReminder(
      entry.key,
      sourceKind: alarm.kind,
      sourceId: alarm.id,
      at: alarm.at,
      title: alarm.title,
      body: alarm.body,
    );
    if (!armed) {
      ok = false;
      // setReminder may have persisted its intent before the OS refused it.
      // Leave the source settings available for a later retry.
      await store.withdrawReminder(entry.key);
    }
  }
  return ok;
}

Future<void> renewInstallments(
  NexModuleStore store,
  AppLocalizations l10n,
) async {
  await serializeInstallments(
    () => reconcileInstallmentAlarms(store, l10n, upkeep: true),
  );
}
