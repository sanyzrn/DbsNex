import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'detail.dart';
import 'dues.dart';
import 'editor.dart';
import 'model.dart';
import 'privacy.dart';
import 'settings.dart';
import 'settings_sheet.dart';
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
  InstalmentSettings _settings = const InstalmentSettings();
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
      final settings = await readInstalmentSettings(widget.store);
      final records = [
        ...await widget.store.list('purchase'),
        ...await widget.store.list('statement'),
      ];
      if (!mounted || generation != _generation) return;
      setState(() {
        _settings = settings;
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

  Map<String, String> get _namedProviders {
    final choices = <String, String>{};
    for (final record in _records) {
      if (!record.valid) continue;
      final key = record.providerFilterKey;
      if (!instalmentProviders.contains(key)) {
        final name = record.providerName.trim();
        choices.putIfAbsent(
          key,
          () => name.isEmpty
              ? installmentsStrings(context, 'providerOther')
              : name,
        );
      }
    }
    for (final provider in _settings.providers) {
      final key = 'custom:${provider.id}';
      if (choices.containsKey(key)) choices[key] = provider.name;
    }
    return choices;
  }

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
      if (!await _openPurchaseEditor()) return;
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

  /// Whether a purchase draft can still be continued: not discarded, and
  /// saved against the base a new purchase starts from.
  bool _restorablePurchaseDraft(Map<String, Object?>? body) =>
      body != null &&
      body['discarded'] != true &&
      body['fields'] is Map &&
      body['base'] == jsonEncode(instalmentNewPurchaseBase);

  /// Opens the purchase editor. An unsaved draft is offered — continued or
  /// replaced — never applied silently, and a draft that was discarded never
  /// comes back.
  Future<bool> _openPurchaseEditor() async {
    final draft = await widget.store.get('draft', 'purchase:new');
    if (!mounted) return false;
    if (_restorablePurchaseDraft(draft)) {
      final answer = await nexShowSheet<String>(
        context: context,
        builder: (sheetContext) {
          final s = installmentsStrings;
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(NexSpacing.md),
              children: [
                Text(
                  s(sheetContext, 'draftFound'),
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  s(sheetContext, 'draftFoundHint'),
                  style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                ListTile(
                  key: const ValueKey('installments-draft-continue'),
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(s(sheetContext, 'draftContinue')),
                  onTap: () => Navigator.pop(sheetContext, 'continue'),
                ),
                ListTile(
                  key: const ValueKey('installments-draft-fresh'),
                  leading: const Icon(Icons.note_add_outlined),
                  title: Text(s(sheetContext, 'draftFresh')),
                  onTap: () => Navigator.pop(sheetContext, 'fresh'),
                ),
              ],
            ),
          );
        },
      );
      if (!mounted || answer == null) return false;
      if (answer == 'fresh') {
        // Discarding a draft touches only the draft — never a purchase, a
        // payment or a reminder — and is confirmed before it happens.
        final s = installmentsStrings;
        final discard = await nexShowDialog<bool>(
          context: context,
          builder: (dialogContext) => NexAlertDialog(
            title: Text(s(dialogContext, 'draftDiscardTitle')),
            content: NexDialogBody(
              child: Text(s(dialogContext, 'draftDiscardBody')),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(s(dialogContext, 'close')),
              ),
              TextButton(
                key: const ValueKey('installments-draft-discard'),
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(dialogContext).colorScheme.error,
                ),
                child: Text(s(dialogContext, 'draftDiscardConfirm')),
              ),
            ],
          ),
        );
        if (discard != true || !mounted) return false;
        try {
          await widget.store.delete('draft', 'purchase:new');
        } catch (_) {
          // Even when the draft cannot be deleted, the marker that
          // supersedes it keeps a fresh form from restoring it.
          try {
            await widget.store.put('draft', 'purchase:new', {
              'v': 1,
              'discarded': true,
            });
          } catch (_) {}
        }
      }
    }
    if (!mounted) return false;
    await Navigator.of(context).push<void>(
      NexPageRoute(
        builder: (_) => instalmentPrivateRoute(
          context,
          InstallmentEditor(store: widget.store, now: _today),
        ),
      ),
    );
    return true;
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

  /// The one filter surface: provider, status and month together, with the
  /// chips on the dashboard showing — and removing — what is active.
  Future<void> _openFilters() async {
    final solar = widget.store.solarCalendar;
    final months =
        <NexModuleMonth>{
          for (final line in _dues.lines(includeClosed: true))
            NexModuleMonth.of(line.due, solar: solar),
        }.toList()..sort((a, b) {
          final ay = a.year * 12 + a.month, by = b.year * 12 + b.month;
          return ay.compareTo(by);
        });
    final current = NexModuleMonth.of(_today, solar: solar);
    await nexShowSheet<void>(
      context: context,
      builder: (sheetContext) => _FilterSheet(
        provider: _provider,
        namedProviders: _namedProviders,
        status: _status,
        month: _month,
        months: months,
        current: current,
        onChanged: (provider, status, month) {
          setState(() {
            _provider = provider;
            _status = status;
            _month = month;
          });
        },
      ),
    );
  }

  Widget _hero(InstallmentLine? next, BigInt overdue) {
    final s = installmentsStrings;
    if (next == null) {
      return NexModuleHero(
        moduleId: 'installments',
        icon: Icons.calendar_view_month_outlined,
        eyebrow: s(context, 'totalRemaining'),
        headline: s(context, 'noNext'),
      );
    }
    final delta = instalmentDaysBetween(_today, next.due);
    final chips = [
      installmentsStrings(
        context,
        delta == 0
            ? 'dueToday'
            : delta < 0
            ? 'late'
            : 'days',
        {'n': delta.abs()},
      ),
      if (next.standing.deadline != null)
        installmentsStrings(context, 'deadlineAt', {
          'date': nexModuleDateLabel(context, next.standing.deadline!),
        }),
      if (overdue > BigInt.zero)
        '${s(context, 'overdue')}: ${instalmentMoney(context, overdue, next.record.unit)}',
    ];
    return NexModuleHero(
      moduleId: 'installments',
      icon: Icons.calendar_view_month_outlined,
      eyebrow: s(context, 'nextPayment'),
      headline: instalmentMoney(context, next.remaining, next.record.unit),
      caption:
          '${next.title} · ${instalmentProviderLabel(context, next.record)}',
      chips: chips,
      semanticsLabel:
          '${s(context, 'nextPayment')}: ${instalmentMoney(context, next.remaining, next.record.unit)}',
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const ValueKey('installments-next'),
          onPressed: () => _open(next),
          icon: const Icon(Icons.arrow_forward),
          label: Text(s(context, 'detail')),
        ),
      ),
    );
  }

  /// The one summary: total remaining, how many payments that is, and — only
  /// when there is overdue money — what is overdue. No second card repeats
  /// it.
  Widget _summary(InstallmentTotals totals, String unit) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return NexPanel(
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    s(context, 'totalRemaining'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  instalmentMoney(context, totals.total, unit),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              [
                s(context, 'nextOf', {'n': totals.lines.length}),
                if (totals.overdue > BigInt.zero)
                  '${s(context, 'overdue')}: ${instalmentMoney(context, totals.overdue, unit)}',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  List<InstalmentRecord> _otherRecords(List<InstallmentLine> openLines) {
    final open = {for (final line in openLines) line.record.id};
    return [
      for (final record in _records)
        if (!open.contains(record.id) &&
            (_provider == 'any' || record.providerFilterKey == _provider))
          record,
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
      month: NexModuleMonth.of(_today, solar: widget.store.solarCalendar),
    );
    final visible = _visible();
    return Scaffold(
      appBar: NexAppBar(
        title: Text(s(context, 'title')),
        actions: [
          const InstallmentPrivacyButton(),
          IconButton(
            key: const ValueKey('installments-settings'),
            tooltip: s(context, 'settings'),
            onPressed: () =>
                showInstalmentSettingsSheet(context, store: widget.store),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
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
          : Builder(
              builder: (context) {
                final solar = widget.store.solarCalendar;
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    NexSpacing.md,
                    NexSpacing.md,
                    NexSpacing.xl +
                        nexBottomInset(context) +
                        kMinInteractiveDimension * 2,
                  ),
                  children: [
                    _hero(totals.next, totals.overdue),
                    const SizedBox(height: NexSpacing.md),
                    _summary(totals, _settings.irrUnit.key),
                    const SizedBox(height: NexSpacing.md),
                    _filterRow(s, solar),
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
                );
              },
            ),
    );
  }

  Widget _filterRow(NexModuleStrings s, bool solar) {
    final active = <({String key, String label, VoidCallback remove})>[
      if (_provider != 'any')
        (
          key: 'installments-filter-chip-provider',
          label:
              _namedProviders[_provider] ??
              instalmentProviderName(context, _provider),
          remove: () => setState(() => _provider = 'any'),
        ),
      if (_status != 'all')
        (
          key: 'installments-filter-chip-status',
          label: s(context, _status),
          remove: () => setState(() => _status = 'all'),
        ),
      if (_month != null)
        (
          key: 'installments-filter-chip-month',
          label: _month!.title(context),
          remove: () => setState(() => _month = null),
        ),
    ];
    return Wrap(
      spacing: NexSpacing.sm,
      runSpacing: NexSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          key: const ValueKey('installments-filters'),
          onPressed: _openFilters,
          icon: const Icon(Icons.filter_list),
          label: Text(s(context, 'filters')),
        ),
        for (final chip in active)
          InputChip(
            key: ValueKey(chip.key),
            label: Text(chip.label),
            onDeleted: chip.remove,
          ),
        if (active.isNotEmpty)
          TextButton(
            key: const ValueKey('installments-filters-clear'),
            onPressed: () => setState(() {
              _provider = 'any';
              _status = 'all';
              _month = null;
            }),
            child: Text(s(context, 'all')),
          ),
      ],
    );
  }
}

/// The inside of the Filters sheet. It writes straight back through
/// [onChanged], so the chips behind the sheet update as each choice is made.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.provider,
    required this.namedProviders,
    required this.status,
    required this.month,
    required this.months,
    required this.current,
    required this.onChanged,
  });

  final String provider, status;
  final Map<String, String> namedProviders;
  final NexModuleMonth? month;
  final List<NexModuleMonth> months;
  final NexModuleMonth current;
  final void Function(String provider, String status, NexModuleMonth? month)
  onChanged;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _provider = widget.provider;
  late String _status = widget.status;
  late NexModuleMonth? _month = widget.month;

  void _apply() => widget.onChanged(_provider, _status, _month);

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    Widget monthRow(NexModuleMonth? month, String label, String key) =>
        ListTile(
          key: ValueKey(key),
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            month == _month
                ? Icons.radio_button_checked
                : Icons.radio_button_off,
          ),
          title: Text(label),
          onTap: () {
            setState(() => _month = month);
            _apply();
          },
        );
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(s(context, 'filters'), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterProvider'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const ['any', 'snappay', 'digipay', 'torobpay', 'other'],
            value: _provider,
            prefix: 'provider',
            onChanged: (v) {
              setState(() => _provider = v);
              _apply();
            },
          ),
          if (widget.namedProviders.isNotEmpty)
            Wrap(
              spacing: NexSpacing.sm,
              children: [
                for (final entry in widget.namedProviders.entries)
                  ChoiceChip(
                    key: ValueKey('installments-filter-provider-${entry.key}'),
                    label: Text(entry.value),
                    selected: _provider == entry.key,
                    onSelected: (_) {
                      setState(() => _provider = entry.key);
                      _apply();
                    },
                  ),
              ],
            ),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterStatus'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const ['all', 'open', 'overdueFilter', 'paidFilter'],
            value: _status,
            onChanged: (v) {
              setState(() => _status = v);
              _apply();
            },
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterMonth'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          monthRow(null, s(context, 'monthAll'), 'installments-month-all'),
          monthRow(
            widget.current,
            s(context, 'monthThis'),
            'installments-month-this',
          ),
          for (final month in widget.months)
            if (month != widget.current)
              monthRow(
                month,
                month.title(context),
                'installments-month-${month.year}-${month.month}',
              ),
          const SizedBox(height: NexSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('installments-filters-reset'),
              onPressed: () {
                setState(() {
                  _provider = 'any';
                  _status = 'all';
                  _month = null;
                });
                _apply();
              },
              child: Text(s(context, 'filtersReset')),
            ),
          ),
        ],
      ),
    );
  }
}
