import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'day_clock.dart';
import 'detail.dart';
import 'dues.dart';
import 'editor.dart';
import 'home_summary.dart';
import 'model.dart';
import 'payment_flow.dart';
import 'plans.dart';
import 'privacy.dart';
import 'settings.dart';
import 'settings_sheet.dart';
import 'statement_editor.dart';
import 'strings.dart';
import 'totals.dart';
import 'widgets.dart';

part 'home_filters.dart';

class InstallmentsHome extends StatefulWidget {
  const InstallmentsHome({
    super.key,
    required this.store,
    this.now,
    this.clock,
  });
  final NexModuleStore store;

  /// A fixed day the dashboard shows facts for. A screen pinned this way
  /// keeps the day it opened with, midnight or not: tests and previews
  /// depend on that determinism.
  final DateTime? now;

  /// The civil-day source the dashboard follows while it stays open. Null
  /// in production, where the phone's local clock is the truth; ignored
  /// when [now] pins the day.
  final DateTime Function()? clock;
  @override
  State<InstallmentsHome> createState() => _InstallmentsHomeState();
}

class _InstallmentsHomeState extends State<InstallmentsHome>
    with WidgetsBindingObserver {
  /// The day the dashboard is showing facts for. It turns at local midnight
  /// and on a resume after one — the groups, the overdue and in-grace
  /// figures and the month choices all follow it — while everything the
  /// person chose stays exactly as it is.
  late DateTime _today;
  late final InstalmentDayClock? _dayClock;
  List<InstalmentRecord> _records = [];
  InstalmentSettings _settings = const InstalmentSettings();
  bool _loading = true, _failed = false;
  int _generation = 0;
  String _provider = 'any', _status = 'all', _view = 'timeline';
  NexModuleMonth? _month;
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    if (widget.now != null) {
      _dayClock = null;
      _today = DateTime(widget.now!.year, widget.now!.month, widget.now!.day);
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

  /// Midnight passed, or a resume found a new day. Only the calendar day
  /// turns here: the records are unchanged, and the person's filters,
  /// scroll and choices stay as they are.
  void _onDayChanged() {
    if (!mounted) return;
    setState(() => _today = _dayClock!.day);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh on resume without rescheduling the armed midnight timer.
    if (state == AppLifecycleState.resumed) {
      _dayClock?.checkNow();
    }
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

  List<InstallmentLine> _visible() => [
    for (final line in _dues.lines(includeClosed: true))
      if (_matchesProvider(line.record) && _matchesRow(line.standing)) line,
  ];

  bool _matchesProvider(InstalmentRecord record) =>
      _provider == 'any' || record.providerFilterKey == _provider;

  bool _matchesRow(RowStanding standing) {
    final month = _month;
    if (month != null &&
        NexModuleMonth.of(standing.due, solar: widget.store.solarCalendar) !=
            month) {
      return false;
    }
    return switch (_status) {
      'open' => standing.remaining > BigInt.zero,
      'overdueFilter' => standing.isOverdue,
      'paidFilter' => standing.isPaid && standing.paid > BigInt.zero,
      _ => true,
    };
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
    await _openNewEditor(choice);
  }

  Future<void> _openNewEditor(String kind) async {
    final purchase = kind == 'purchase';
    final draftId = '$kind:new';
    final Map<String, Object?>? draft;
    try {
      draft = await NexModuleFormDraft.read(
        widget.store,
        draftId,
        purchase ? instalmentNewPurchaseBase : instalmentNewStatementBase,
      );
    } catch (_) {
      if (mounted) {
        final s = installmentsStrings;
        nexShowBanner(
          context,
          message: s(context, 'draftReadError'),
          kind: NexBannerKind.failed,
          actionLabel: s(context, 'retry'),
          onAction: () => unawaited(_openNewEditor(kind)),
        );
      }
      return;
    }
    if (!mounted) return;
    if (draft != null) {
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
                  s(
                    sheetContext,
                    purchase ? 'draftFound' : 'statementDraftFound',
                  ),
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
      if (!mounted || answer == null) return;
      if (answer == 'fresh') {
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
        if (discard != true || !mounted) return;
        if (!await NexModuleFormDraft.discard(widget.store, draftId)) {
          if (mounted) {
            nexShowBanner(
              context,
              message: s(context, 'saveFailed'),
              kind: NexBannerKind.failed,
            );
          }
          return;
        }
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      NexPageRoute(
        builder: (_) => instalmentPrivateRoute(
          context,
          purchase
              ? InstallmentEditor(store: widget.store, now: _today)
              : StatementEditor(store: widget.store, now: _today),
        ),
      ),
    );
    if (mounted) unawaited(_load());
  }

  Future<void> _open(InstallmentLine line) => _openRecord(line.record);

  /// Records a payment for a row straight from the dashboard. The notice
  /// offers Undo, so the trip is safe.
  Future<void> _pay(InstallmentLine line) async {
    final updated = await recordInstalmentPayment(
      context,
      store: widget.store,
      record: line.record,
      rowId: line.standing.row.id,
      today: _today,
    );
    if (!mounted || updated == null) return;
    unawaited(_load());
  }

  Future<void> _payPlan(InstallmentPlan plan) async {
    final next = plan.next;
    if (next == null) return;
    final updated = await recordInstalmentPayment(
      context,
      store: widget.store,
      record: plan.record,
      rowId: next.row.id,
      today: _today,
    );
    if (!mounted || updated == null) return;
    unawaited(_load());
  }

  bool _matchesPlan(InstallmentPlan plan) {
    if (!_matchesProvider(plan.record)) return false;
    final month = _month;
    if (month != null &&
        !plan.hasDueIn(month, solar: widget.store.solarCalendar)) {
      return false;
    }
    return plan.matchesStatus(_status);
  }

  List<InstallmentPlan> _visiblePlans(List<InstallmentPlan> plans) => [
    for (final plan in plans)
      if (_matchesPlan(plan)) plan,
  ];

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
          for (final record in _records)
            if (record.valid)
              for (final standing in record.standings(_today))
                NexModuleMonth.of(standing.due, solar: solar),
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
    final heroAmount = instalmentMoney(
      context,
      next.remaining,
      next.record.unit,
    );
    final chips = [
      instalmentDueLabel(context, _today, next.due),
      if (next.standing.deadline != null)
        installmentsStrings(context, 'deadlineAt', {
          'date': nexModuleDateLabel(context, next.standing.deadline!),
        }),
      if (overdue > BigInt.zero)
        '${s(context, 'overdue')}: ${instalmentMoney(context, overdue, _settings.irrUnit.key)}',
    ];
    final detailAction = TextButton.icon(
      key: const ValueKey('installments-next'),
      onPressed: () => _open(next),
      icon: const Icon(Icons.arrow_forward),
      label: Text(s(context, 'detail')),
    );
    return NexModuleHero(
      moduleId: 'installments',
      icon: Icons.calendar_view_month_outlined,
      eyebrow: s(context, delta < 0 ? 'oldestUnpaid' : 'nextPayment'),
      headline: heroAmount,
      caption:
          '${next.title} · ${instalmentProviderLabel(context, next.record)}',
      chips: chips,
      semanticsLabel:
          '${s(context, delta < 0 ? 'oldestUnpaid' : 'nextPayment')}: ${instalmentMoneySemantics(context, heroAmount) ?? heroAmount}',
      child: delta < 0
          ? Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                detailAction,
                FilledButton.tonalIcon(
                  key: const ValueKey('installments-overdue-pay'),
                  onPressed: () => _pay(next),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s(context, 'payOldest')),
                ),
              ],
            )
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: detailAction,
            ),
    );
  }

  /// Two ways to read the same records: the schedule by date, or the
  /// purchases by how far each has come. The toggle sits with the filters,
  /// so the first payment stays on the first screen. Both views honor the
  /// same provider, status and month choices.
  void _toggleView() =>
      setState(() => _view = _view == 'timeline' ? 'plans' : 'timeline');

  /// The shelf keeps references and linked purchases reachable with the same
  /// row filters as the dashboard. Unreadable records can still be opened.
  List<InstalmentRecord> _otherRecords(Set<(String, String)> shown) => [
    for (final record in _records)
      if (!shown.contains((record.kind, record.id)) &&
          _matchesProvider(record) &&
          (!record.valid || record.standings(_today).any(_matchesRow)))
        record,
  ];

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
      InstallmentGroup.reduced,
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
            InstallmentGroup.reduced => Icons.remove_circle_outline,
            InstallmentGroup.cancelled => Icons.block_outlined,
          },
          title: installmentsStrings(context, switch (group) {
            InstallmentGroup.overdue => 'groupsOverdue',
            InstallmentGroup.grace => 'groupsGrace',
            InstallmentGroup.today => 'groupsToday',
            InstallmentGroup.next7 => 'groupsNext7',
            InstallmentGroup.later => 'groupsLater',
            InstallmentGroup.paid => 'statusPaid',
            InstallmentGroup.reduced => 'rowReduced',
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
        // A closed group says what was paid or reduced, not a zero that
        // reads like a mistake; a cancelled group has no amount to sum.
        if (group != InstallmentGroup.cancelled && dayItems.length > 1) {
          result.add(
            InstalmentDayHeading(
              day: day,
              count: dayItems.length,
              amount: instalmentMoney(
                context,
                dayItems.fold(BigInt.zero, (sum, line) {
                  final standing = line.standing;
                  return standing.remaining > BigInt.zero
                      ? sum + standing.remaining
                      : sum + standing.paid + standing.adjusted;
                }),
                _settings.irrUnit.key,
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
              onPay: () => _pay(line),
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
    final visible = _view == 'timeline'
        ? _visible()
        : const <InstallmentLine>[];
    final visiblePlans = _view == 'plans'
        ? _visiblePlans(instalmentPlans(_dues))
        : const <InstallmentPlan>[];
    final shown = _view == 'timeline'
        ? {for (final line in visible) (line.record.kind, line.record.id)}
        : {for (final plan in visiblePlans) (plan.record.kind, plan.record.id)};
    final others = _otherRecords(shown);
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
                return NexScrollFrame(
                  child: ListView(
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
                      instalmentHomeSummary(
                        context,
                        totals,
                        _settings.irrUnit.key,
                      ),
                      const SizedBox(height: NexSpacing.md),
                      _filterRow(s, solar),
                      const SizedBox(height: NexSpacing.md),
                      if (_view == 'timeline') ...[
                        if (visible.isEmpty && others.isEmpty)
                          Text(s(context, 'noMatches')),
                        ..._grouped(visible),
                      ] else ...[
                        if (visiblePlans.isEmpty && others.isEmpty)
                          Text(s(context, 'noMatches')),
                        for (final plan in visiblePlans)
                          InstallmentPlanCard(
                            key: ValueKey(
                              'installments-plan-${plan.record.kind}-${plan.record.id}',
                            ),
                            plan: plan,
                            onTap: () => _openRecord(plan.record),
                            onPay: plan.next == null
                                ? null
                                : () => _payPlan(plan),
                          ),
                      ],
                      if (others.isNotEmpty) ...[
                        const SizedBox(height: NexSpacing.md),
                        NexShelfHeading(
                          icon: Icons.folder_outlined,
                          title: s(context, 'otherRecords'),
                        ),
                        for (final record in others)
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
          key: const ValueKey('installments-view'),
          onPressed: _toggleView,
          icon: Icon(
            _view == 'timeline'
                ? Icons.shopping_bag_outlined
                : Icons.view_agenda_outlined,
          ),
          label: Text(
            s(context, _view == 'timeline' ? 'viewPlans' : 'viewTimeline'),
          ),
        ),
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
