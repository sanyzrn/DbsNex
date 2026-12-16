import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../l10n/app_localizations.dart';
import '../modules/lent_borrowed/loan_dates.dart';
import '../modules/lent_borrowed/loan_math.dart';
import '../modules/lent_borrowed/loan_model.dart';
import '../modules/lent_borrowed/module.dart';
import '../modules/nex_module_store.dart';
import '../platform/module_notification.dart';
import '../platform/module_notification_route.dart';
import '../platform/nex_services.dart';
import 'plan_calendar_model.dart';

/// Project only unpaid money records with a real due day. Reminder timestamps
/// and the names and amounts of private records never enter the calendar.
List<PlanLoanDue> planLoanDues(
  Iterable<ModuleRecord> records,
  Iterable<ModuleRecord> returns,
) {
  final loans = [
    for (final record in records)
      if (record.body['archived'] != true) Loan.fromRecord(record),
  ].where((loan) => loan.kind == LoanKind.money && loan.due != null);
  final history = LoanMath.returnsByLoan(
    returns.map(LoanReturn.fromRecord).toList(),
  );
  return [
    for (final loan in loans)
      if (parseCivilDate(loan.due!) case final date?)
        if (!LoanMath.standing(loan, history[loan.id] ?? const []).settled)
          (
            id: loan.id,
            day: DateTime(date.year, date.month, date.day),
            lent: loan.direction == LoanDirection.lent,
          ),
  ];
}

/// Keeps loan loading/failures separate from the core calendar and live
/// refreshes when a payment, loan, or due date changes.
class PlanLoanDues extends StatefulWidget {
  const PlanLoanDues({
    super.key,
    required this.services,
    required this.builder,
  });

  final NexServices services;
  final Widget Function(
    BuildContext context,
    List<PlanLoanDue> dues,
    ValueChanged<PlanLoanDue>? open,
  )
  builder;

  @override
  State<PlanLoanDues> createState() => _PlanLoanDuesState();
}

class _PlanLoanDuesState extends State<PlanLoanDues> {
  static const _module = LentBorrowedModule();
  StreamSubscription<void>? _changes;
  Future<List<PlanLoanDue>>? _dues;
  bool get _enabled => _module.isOn(widget.services.preferences);

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(covariant PlanLoanDues oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services) {
      oldWidget.services.preferences.removeListener(_preferencesChanged);
      unawaited(_changes?.cancel());
      _listen();
    }
  }

  void _listen() {
    widget.services.preferences.addListener(_preferencesChanged);
    final store = NexModuleStore(widget.services, _module.id);
    _changes = store.changes.listen((_) {
      if (_enabled) _refresh();
    });
    _dues = _enabled ? _read(store) : null;
  }

  void _preferencesChanged() {
    if (_enabled != (_dues != null)) _refresh();
  }

  void _refresh() {
    final future = _enabled
        ? _read(NexModuleStore(widget.services, _module.id))
        : null;
    setState(() {
      _dues = future;
    });
  }

  @override
  void dispose() {
    widget.services.preferences.removeListener(_preferencesChanged);
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<List<PlanLoanDue>> _read(NexModuleStore store) async {
    final (loans, returns) = await (
      store.list('loan'),
      store.list('return'),
    ).wait;
    return planLoanDues(loans, returns);
  }

  Future<void> _open(PlanLoanDue due) => nexOpenModuleNotification(
    context,
    target: NexModuleTarget(_module.id, kind: 'loan', id: due.id),
    services: widget.services,
    preferences: widget.services.preferences,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _dues,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_enabled && snapshot.hasError)
          TextButton(
            onPressed: _refresh,
            child: Text(AppLocalizations.of(context).planLoanDuesRetry),
          ),
        widget.builder(
          context,
          _enabled ? snapshot.data ?? const [] : const [],
          _enabled ? (due) => unawaited(_open(due)) : null,
        ),
      ],
    ),
  );
}
