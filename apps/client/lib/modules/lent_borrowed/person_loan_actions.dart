import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'irr_unit.dart';
import 'loan_dates.dart';
import 'loan_math.dart';
import 'loan_model.dart';
import 'module.dart';
import 'money_format.dart';
import 'reminder_section.dart';
import 'return_sheet.dart';

/// Quick actions reuse the original record's return history and alarm.
class PersonLoanActions extends StatelessWidget {
  const PersonLoanActions({
    super.key,
    required this.store,
    required this.loan,
    required this.standing,
    required this.returns,
    required this.unit,
    required this.openAction,
  });

  final NexModuleStore store;
  final Loan loan;
  final LoanStanding standing;
  final List<LoanReturn> returns;
  final IrrUnit unit;
  final Future<void> Function(Future<void> Function()) openAction;

  @override
  Widget build(BuildContext context) {
    if (standing.settled) return const SizedBox.shrink();
    final fa = NexModuleStrings.persian(context);
    final theme = Theme.of(context);
    final due = loan.due == null ? null : parseCivilDate(loan.due!);
    final money = loan.kind == LoanKind.money;
    final confirmLabel = money
        ? loan.direction == LoanDirection.lent
              ? (fa ? 'ثبت دریافتی' : 'Record receipt')
              : (fa ? 'ثبت پرداخت' : 'Record payment')
        : lentStrings(context, 'recordReturn');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (standing.returned > 0)
          Text(
            fa
                ? 'تسویه‌شده: ${_returned(fa)}'
                : 'Already returned: ${_returned(fa)}',
            style: theme.textTheme.bodySmall,
          ),
        Wrap(
          spacing: NexSpacing.xs,
          children: [
            TextButton(
              key: ValueKey('person-return-${loan.id}'),
              onPressed: () => unawaited(
                openAction(
                  () => showReturnSheet(
                    context,
                    store,
                    loan: loan,
                    returns: returns,
                    unit: unit,
                  ),
                ),
              ),
              child: Text(confirmLabel),
            ),
            if (due != null)
              IconButton(
                key: ValueKey('person-reminder-${loan.id}'),
                tooltip: lentStrings(context, 'reminderTitle'),
                icon: const Icon(Icons.notifications_none_outlined),
                onPressed: () =>
                    unawaited(openAction(() => _remind(context, due))),
              ),
          ],
        ),
      ],
    );
  }

  String _returned(bool fa) => loan.kind == LoanKind.money
      ? formatAmount(standing.returned, loan.currency, loan.digits, fa, unit)
      : formatNumber(standing.returned, fa);

  Future<void> _remind(BuildContext context, DateTime day) =>
      nexShowSheet<void>(
        context: context,
        builder: (context) => SingleChildScrollView(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                lentStrings(context, 'reminderTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.sm),
              NexModuleReminderControl(
                store: store,
                sourceKind: 'loan',
                sourceId: loan.id,
                initial: DateTime(day.year, day.month, day.day),
                body: loanReminderBody(context, loan, standing, unit),
              ),
            ],
          ),
        ),
      );
}
