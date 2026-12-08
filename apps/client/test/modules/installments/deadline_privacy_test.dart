import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/installments/irr_unit.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/money_format.dart';
import 'package:nex_client/modules/installments/reminders.dart';
import 'package:nex_client/modules/installments/strings.dart';

import 'fixtures.dart';

/// The deadline alarms follow the same lock-screen rule as the due-date
/// alarms: off keeps every body generic, on shows the provider and the
/// amount. The wiring — which alarms exist, when they ring and where they
/// route — is unchanged; only the body of a deadline alarm is corrected.
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  final today = DateTime(2026, 2, 1);

  InstalmentRecord withAlert(InstalmentRecord record, bool privateAlert) =>
      InstalmentRecord(record.id, record.kind, {
        ...record.raw,
        'privateAlert': privateAlert,
      });

  InstalmentRecord bothKinds({required bool privateAlert}) => withAlert(
    purchase(
      remind: true,
      remindDeadline: true,
      rows: [rowBody('r1', 250000, due: '2026-02-10', deadline: '2026-02-15')],
    ),
    privateAlert,
  );

  test('the deadline body honors the lock-screen detail preference', () {
    final record = bothKinds(privateAlert: true);
    final standing = record.standing('r1', today);
    final due = instalmentAlarmText(
      record,
      standing,
      l10n,
      type: 'due',
      days: 0,
    );
    final deadline = instalmentAlarmText(
      record,
      standing,
      l10n,
      type: 'deadline',
      days: 0,
    );
    // Both alarm types carry the detail the preference asks for.
    final amount = formatAmount(
      250000,
      'IRR',
      0,
      false,
      IrrUnit.fromKey('toman'),
    );
    expect(due, contains('DigiPay'));
    expect(due, contains(amount));
    expect(deadline, contains('DigiPay'));
    expect(deadline, contains(amount));
    expect(deadline, contains('deadline'));
    // And they stay two different alarms, as the plan intends.
    expect(due, isNot(equals(deadline)));
  });

  test('the default and the opt-out stay generic', () {
    final record = bothKinds(privateAlert: false);
    final standing = record.standing('r1', today);
    final due = instalmentAlarmText(
      record,
      standing,
      l10n,
      type: 'due',
      days: 0,
    );
    final deadline = instalmentAlarmText(
      record,
      standing,
      l10n,
      type: 'deadline',
      days: 0,
    );
    expect(due, installmentsStrings.text(l10n, 'reminderBodyPrivate'));
    expect(deadline, installmentsStrings.text(l10n, 'reminderBodyDeadline'));
    // Generic means no provider and no amount, for either type.
    for (final body in [due, deadline]) {
      expect(body, isNot(contains('DigiPay')));
      expect(body, isNot(contains('tomans')));
    }
  });

  test('the Persian bodies carry the same rule', () {
    final fa = lookupAppLocalizations(const Locale('fa'));
    final record = bothKinds(privateAlert: true);
    final standing = record.standing('r1', today);
    final deadline = instalmentAlarmText(
      record,
      standing,
      fa,
      type: 'deadline',
      days: 0,
    );
    final amount = formatAmount(
      250000,
      'IRR',
      0,
      true,
      IrrUnit.fromKey('toman'),
    );
    expect(deadline, contains(installmentsStrings.text(fa, 'providerDigipay')));
    expect(deadline, contains(amount));
    // The generic deadline body is still the opted-out one.
    final generic = instalmentAlarmText(
      bothKinds(privateAlert: false),
      standing,
      fa,
      type: 'deadline',
      days: 0,
    );
    expect(generic, installmentsStrings.text(fa, 'reminderBodyDeadline'));
    expect(generic, isNot(contains(amount)));
  });

  test('the alarm plan itself is unchanged by the preference', () {
    // Whatever the preference, the same alarms ring at the same times and
    // keep the same keys — only the body text differs.
    for (final alert in [true, false]) {
      final record = bothKinds(privateAlert: alert);
      final plan = instalmentAlarmPlan(
        record,
        record.standing('r1', today),
        today,
      );
      expect(plan, hasLength(4));
      expect(plan.where((a) => a.type == 'due'), hasLength(2));
      expect(plan.where((a) => a.type == 'deadline'), hasLength(2));
      expect(
        plan.map((a) => '${a.type}:${a.days}'),
        containsAllInOrder(['due:2', 'due:0', 'deadline:2', 'deadline:0']),
      );
    }
  });
}
