import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'detail.dart';
import 'dues.dart';
import 'editor.dart';
import 'model.dart';
import 'privacy.dart';
import 'statement_editor.dart';
import 'strings.dart';
import 'totals.dart';
import 'widgets.dart';

class InstallmentsHome extends StatefulWidget {
  const InstallmentsHome({super.key, required this.store, this.now});
  final NexModuleStore store;
  final DateTime? now;
  @override
  State<InstallmentsHome> createState() => _InstallmentsHomeState();
}

class _InstallmentsHomeState extends State<InstallmentsHome> {
  late final _today = DateTime(
    widget.now?.year ?? DateTime.now().year,
    widget.now?.month ?? DateTime.now().month,
    widget.now?.day ?? DateTime.now().day,
  );
  List<InstalmentRecord> _records = [];
  bool _loading = true, _failed = false;
  int _generation = 0;
  String _provider = 'any', _status = 'all';
  NexModuleMonth? _month;
  StreamSubscription<void>? _changes;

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
    final generation = ++_generation;
    try {
      final records = [
        ...await widget.store.list('purchase'),
        ...await widget.store.list('statement'),
      ];
      if (!mounted || generation != _generation) return;
      setState(() {
        _records = [
          for (final record in records) InstalmentRecord.fromRecord(record),
        ];
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  InstallmentDues get _dues => InstallmentDues(_records, today: _today);

  List<InstallmentLine> _visible() {
    final all = _dues.lines(includeClosed: true);
    final solar = widget.store.solarCalendar;
    return [
      for (final line in all)
        if (_provider == 'any' || line.provider == _provider)
          if (_status == 'all' ||
              (_status == 'open' && line.standing.remaining > BigInt.zero) ||
              (_status == 'overdueFilter' && line.standing.isOverdue) ||
              (_status == 'paidFilter' && line.standing.isPaid))
            if (_month == null || _sameMonth(line.due, _month!, solar: solar))
              line,
    ];
  }

  bool _sameMonth(DateTime day, NexModuleMonth month, {required bool solar}) {
    final own = NexModuleMonth.of(day, solar: solar);
    return own == month;
  }

  Future<void> _add() async {
    final choice = await nexShowSheet<String>(
      context: context,
      builder: (sheetContext) {
        final s = installmentsStrings;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(NexSpacing.md),
            children: [
              Text(
                s(context, 'addSheetTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.md),
              ListTile(
                key: const ValueKey('installments-add-purchase'),
                leading: const Icon(Icons.shopping_bag_outlined),
                title: Text(s(context, 'addPurchase')),
                subtitle: Text(s(context, 'addPurchaseHint')),
                onTap: () => Navigator.pop(sheetContext, 'purchase'),
              ),
              ListTile(
                key: const ValueKey('installments-add-statement'),
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(s(context, 'addStatement')),
                subtitle: Text(s(context, 'addStatementHint')),
                onTap: () => Navigator.pop(sheetContext, 'statement'),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || choice == null) return;
    if (choice == 'purchase') {
      await Navigator.of(context).push<void>(
        NexPageRoute(
          builder: (_) => instalmentPrivateRoute(
            context,
            InstallmentEditor(store: widget.store),
          ),
        ),
      );
    } else {
      await Navigator.of(context).push<void>(
        NexPageRoute(
          builder: (_) => instalmentPrivateRoute(
            context,
            StatementEditor(store: widget.store),
          ),
        ),
      );
    }
    unawaited(_load());
  }

  Future<void> _open(InstallmentLine line) => _openRecord(line.record);

  Future<void> _openRecord(InstalmentRecord record) =>
      Navigator.of(context).push<void>(
        NexPageRoute(
          builder: (_) => instalmentPrivateRoute(
            context,
            InstallmentDetailPage(
              store: widget.store,
              kind: record.kind,
              id: record.id,
            ),
          ),
        ),
      );

  Future<void> _pickMonth() async {
    final solar = widget.store.solarCalendar;
    final months =
        <NexModuleMonth>{
          for (final line in _dues.lines(includeClosed: true))
            NexModuleMonth.of(line.due, solar: solar),
        }.toList()..sort((a, b) {
          final ay = a.year * 12 + a.month, by = b.year * 12 + b.month;
          return ay.compareTo(by);
        });
    final picked = await nexShowSheet<NexModuleMonth?>(
      context: context,
      builder: (sheetContext) {
        final s = installmentsStrings;
        final current = NexModuleMonth.of(_today, solar: solar);
        Widget row(NexModuleMonth? month, String label, String key) => ListTile(
          key: ValueKey(key),
          leading: Icon(
            month == _month
                ? Icons.radio_button_checked
                : Icons.radio_button_off,
          ),
          title: Text(label),
          onTap: () => Navigator.pop(sheetContext, month),
        );
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(NexSpacing.md),
            children: [
              Text(
                s(context, 'filterMonth'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.sm),
              row(null, s(context, 'monthAll'), 'installments-month-all'),
              row(current, s(context, 'monthThis'), 'installments-month-this'),
              for (final month in months)
                if (month != current)
                  row(
                    month,
                    month.title(context),
                    'installments-month-${month.year}-${month.month}',
                  ),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _month = picked);
  }

  Widget _overview(InstallmentTotals totals, String unit) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    Widget row(String label, BigInt amount, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            instalmentMoney(context, amount, unit),
            style: theme.textTheme.titleMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
    return NexPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s(context, 'overview'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          row(s(context, 'overdue'), totals.overdue, theme.colorScheme.error),
          row(
            _month == null ? s(context, 'thisMonth') : _month!.title(context),
            totals.thisMonth,
            theme.colorScheme.primary,
          ),
          row(
            s(context, 'totalRemaining'),
            totals.total,
            theme.colorScheme.onSurface,
          ),
        ],
      ),
    );
  }

  Widget _next(InstallmentLine? next) {
    if (next == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = installmentsStrings;
    return NexPanel(
      child: InkWell(
        key: const ValueKey('installments-next'),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: () => _open(next),
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Row(
            children: [
              Icon(Icons.event_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s(context, 'nextPayment'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      next.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${instalmentProviderName(context, next.provider)} · ${nexModuleDateLabel(context, next.due)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Text(
                instalmentMoney(context, next.remaining, next.record.unit),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<InstalmentRecord> _otherRecords(List<InstallmentLine> openLines) {
    final open = {for (final line in openLines) line.record.id};
    return [
      for (final record in _records)
        if (!open.contains(record.id)) record,
    ];
  }

  List<Widget> _grouped(List<InstallmentLine> lines) {
    final result = <Widget>[];
    final groups = <InstallmentGroup, List<InstallmentLine>>{};
    for (final line in lines) {
      groups
          .putIfAbsent(instalmentGroup(line.standing, _today), () => [])
          .add(line);
    }
    for (final group in [
      InstallmentGroup.overdue,
      InstallmentGroup.grace,
      InstallmentGroup.today,
      InstallmentGroup.next7,
      InstallmentGroup.later,
      InstallmentGroup.paid,
      InstallmentGroup.cancelled,
    ]) {
      final items = groups[group];
      if (items == null || items.isEmpty) continue;
      result.add(
        NexShelfHeading(
          icon: switch (group) {
            InstallmentGroup.overdue => Icons.warning_amber_outlined,
            InstallmentGroup.grace => Icons.hourglass_top_outlined,
            InstallmentGroup.today => Icons.today_outlined,
            InstallmentGroup.next7 => Icons.date_range_outlined,
            InstallmentGroup.later => Icons.event_outlined,
            InstallmentGroup.paid => Icons.check_circle_outline,
            InstallmentGroup.cancelled => Icons.block_outlined,
          },
          title: installmentsStrings(context, switch (group) {
            InstallmentGroup.overdue => 'groupsOverdue',
            InstallmentGroup.grace => 'groupsGrace',
            InstallmentGroup.today => 'groupsToday',
            InstallmentGroup.next7 => 'groupsNext7',
            InstallmentGroup.later => 'groupsLater',
            InstallmentGroup.paid => 'statusPaid',
            InstallmentGroup.cancelled => 'statusCancelled',
          }),
        ),
      );
      final byDay = <DateTime, List<InstallmentLine>>{};
      for (final item in items) {
        byDay
            .putIfAbsent(
              DateTime(item.due.year, item.due.month, item.due.day),
              () => [],
            )
            .add(item);
      }
      final days = byDay.keys.toList()..sort();
      for (final day in days) {
        final dayItems = byDay[day]!;
        if (dayItems.length > 1) {
          result.add(
            InstalmentDayHeading(
              day: day,
              count: dayItems.length,
              amount: instalmentMoney(
                context,
                dayItems.fold(BigInt.zero, (sum, line) => sum + line.remaining),
                dayItems.first.record.unit,
              ),
            ),
          );
        }
        for (final line in dayItems) {
          result.add(
            InstalmentLineTile(
              key: ValueKey('installments-line-${line.standing.row.id}'),
              line: line,
              today: _today,
              onTap: () => _open(line),
            ),
          );
        }
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final openLines = _dues.lines();
    final totals = InstallmentTotals.of(
      openLines,
      today: _today,
      solar: widget.store.solarCalendar,
      month:
          _month ??
          NexModuleMonth.of(_today, solar: widget.store.solarCalendar),
    );
    final unit = openLines.isEmpty ? 'toman' : openLines.first.record.unit;
    final visible = _visible();
    return Scaffold(
      appBar: NexAppBar(
        title: Text(s(context, 'title')),
        actions: const [InstallmentPrivacyButton()],
      ),
      floatingActionButton: _records.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              key: const ValueKey('installments-add'),
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(s(context, 'add')),
            ),
      body: _failed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: s(context, 'readError'),
              action: TextButton(
                onPressed: _load,
                child: Text(s(context, 'retry')),
              ),
            )
          : _records.isEmpty
          ? NexEmptyState(
              icon: Icons.calendar_view_month_outlined,
              message: s(context, 'empty'),
              action: FilledButton.icon(
                key: const ValueKey('installments-add'),
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: Text(s(context, 'add')),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.xl +
                    nexBottomInset(context) +
                    kMinInteractiveDimension * 2,
              ),
              children: [
                NexModuleHero(
                  moduleId: 'installments',
                  icon: Icons.calendar_view_month_outlined,
                  eyebrow: s(context, 'totalRemaining'),
                  headline: instalmentMoney(context, totals.total, unit),
                  caption: openLines.isEmpty
                      ? s(context, 'noNext')
                      : s(context, 'nextOf', {'n': openLines.length}),
                  chips: [
                    '${s(context, 'overdue')}: ${instalmentMoney(context, totals.overdue, unit)}',
                    '${_month == null ? s(context, 'thisMonth') : _month!.title(context)}: ${instalmentMoney(context, totals.thisMonth, unit)}',
                  ],
                  child: openLines.isEmpty
                      ? null
                      : Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => _open(totals.next!),
                            icon: const Icon(Icons.arrow_forward),
                            label: Text(s(context, 'nextPayment')),
                          ),
                        ),
                ),
                const SizedBox(height: NexSpacing.md),
                _overview(totals, unit),
                const SizedBox(height: NexSpacing.md),
                _next(totals.next),
                const SizedBox(height: NexSpacing.md),
                Text(
                  s(context, 'filterProvider'),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: NexSpacing.xs),
                InstallmentChoices(
                  values: const [
                    'any',
                    'snappay',
                    'digipay',
                    'torobpay',
                    'other',
                  ],
                  value: _provider,
                  prefix: 'provider',
                  onChanged: (v) => setState(() => _provider = v),
                ),
                const SizedBox(height: NexSpacing.sm),
                Text(
                  s(context, 'filterStatus'),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: NexSpacing.xs),
                InstallmentChoices(
                  values: const ['all', 'open', 'overdueFilter', 'paidFilter'],
                  value: _status,
                  onChanged: (v) => setState(() => _status = v),
                ),
                const SizedBox(height: NexSpacing.sm),
                Wrap(
                  spacing: NexSpacing.sm,
                  children: [
                    TextButton.icon(
                      key: const ValueKey('installments-month'),
                      onPressed: _pickMonth,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(
                        _month == null
                            ? s(context, 'monthAll')
                            : _month!.title(context),
                      ),
                    ),
                    if (_month != null)
                      TextButton(
                        onPressed: () => setState(() => _month = null),
                        child: Text(s(context, 'all')),
                      ),
                  ],
                ),
                const SizedBox(height: NexSpacing.md),
                if (visible.isEmpty) Text(s(context, 'noMatches')),
                ..._grouped(visible),
                if (_otherRecords(openLines).isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.md),
                  NexShelfHeading(
                    icon: Icons.folder_outlined,
                    title: s(context, 'otherRecords'),
                  ),
                  for (final record in _otherRecords(openLines))
                    InstallmentRecordTile(
                      key: ValueKey(
                        'installments-record-${record.kind}-${record.id}',
                      ),
                      record: record,
                      today: _today,
                      onTap: () => _openRecord(record),
                    ),
                ],
              ],
            ),
    );
  }
}
