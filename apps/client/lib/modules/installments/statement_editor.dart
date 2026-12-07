import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'editor_widgets.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'privacy.dart';
import 'repository.dart';
import 'strings.dart';
import 'widgets.dart';

/// The statement-only path: only the open rows or the monthly statement,
/// without guessing the original price or the earlier instalments. A
/// statement can be the debt itself, with purchases as its details, or it can
/// be a matching reference while the purchases keep their own schedules.
class StatementEditor extends StatefulWidget {
  const StatementEditor({super.key, required this.store, this.existing});
  final NexModuleStore store;
  final InstalmentRecord? existing;
  @override
  State<StatementEditor> createState() => _StatementEditorState();
}

class _StatementEditorState extends State<StatementEditor> {
  late final _repo = InstallmentRepository(widget.store);
  final _title = TextEditingController();
  final _date = TextEditingController();
  final _total = NexMoneyController();
  final _order = TextEditingController();
  final _note = TextEditingController();
  final _receipt = TextEditingController();
  final _rows = <InstallmentRowDraft>[];
  List<InstalmentRecord> _purchases = [];
  Set<String> _linked = {};
  String _provider = 'digipay', _unit = 'toman', _mode = 'debt';
  bool _saving = false, _failed = false;
  String? _error;
  NexModuleFormDraft? _draft;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _title.text = existing.title;
      _provider = existing.provider;
      _unit = existing.unit;
      _mode = existing.mode;
      _date.text = existing.raw['statementDate'] as String? ?? '';
      _order.text = existing.raw['orderNumber'] as String? ?? '';
      _note.text = existing.raw['note'] as String? ?? '';
      _receipt.text = existing.raw['receiptRef'] as String? ?? '';
      _total.text = _edit(existing.total ?? BigInt.zero);
      _linked = {...existing.linkedPurchaseIds};
      for (final row in existing.rows) {
        _rows.add(
          InstallmentRowDraft(
            row.id,
            _edit(row.amountRial),
            instalmentDayKey(row.due!),
            row.deadline == null ? '' : instalmentDayKey(row.deadline!),
          ),
        );
      }
    } else {
      _date.text = instalmentDayKey(DateTime.now());
      _rows.add(InstallmentRowDraft(widget.store.newId(), '', _date.text, ''));
    }
    _draft = NexModuleFormDraft(
      widget.store,
      'statement:${existing?.id ?? 'new'}',
      existing?.raw ?? const {'v': 1, 'kind': 'statement'},
      {
        'title': _title,
        'date': _date,
        'total': _total,
        'order': _order,
        'note': _note,
        'receipt': _receipt,
      },
      () => {
        'provider': _provider,
        'unit': _unit,
        'mode': _mode,
        'linked': _linked.toList(),
        'rows': [
          for (final row in _rows)
            {
              'id': row.id,
              'amount': row.amount.text,
              'due': row.due.text,
              'deadline': row.deadline.text,
            },
        ],
      },
    );
    _draft?.start();
    if (existing == null) unawaited(_loadDraft());
    unawaited(_loadPurchases());
  }

  Future<void> _loadDraft() async {
    final body = await _draft?.load();
    if (body == null || !mounted) return;
    _draft?.apply(body);
    _provider = body['provider'] as String? ?? _provider;
    _unit = body['unit'] as String? ?? _unit;
    _mode = body['mode'] as String? ?? _mode;
    final linked = body['linked'];
    if (linked is List) {
      _linked = {
        for (final id in linked)
          if (id is String) id,
      };
    }
    final rows = body['rows'];
    if (rows is List) {
      for (final row in _rows) {
        row.dispose();
      }
      _rows.clear();
      for (final raw in rows) {
        if (raw is Map) {
          _rows.add(
            InstallmentRowDraft(
              raw['id'] as String? ?? widget.store.newId(),
              raw['amount'] as String? ?? '',
              raw['due'] as String? ?? '',
              raw['deadline'] as String? ?? '',
            ),
          );
        }
      }
    }
    if (mounted) setState(() {});
  }

  String _edit(BigInt rial) {
    final value = int.tryParse(rial.toString());
    return value == null
        ? rial.toString()
        : amountInput(value, 'IRR', 0, IrrUnit.fromKey(_unit));
  }

  Future<void> _loadPurchases() async {
    try {
      final records = await widget.store.list('purchase');
      if (!mounted) return;
      setState(() {
        _purchases = [
          for (final record in records) InstalmentRecord.fromRecord(record),
        ];
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _draft?.close();
    for (final row in _rows) {
      row.dispose();
    }
    _title.dispose();
    _date.dispose();
    _total.dispose();
    _order.dispose();
    _note.dispose();
    _receipt.dispose();
    super.dispose();
  }

  BigInt? get _amount {
    final amount = parseAmount(_total.text, 'IRR', 0, IrrUnit.fromKey(_unit));
    return amount == null ? null : BigInt.from(amount);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final title = _title.text.trim();
      final total = _amount;
      if (title.isEmpty) {
        _error = installmentsStrings(context, 'validationTitle');
        return;
      }
      if (total == null || total <= BigInt.zero) {
        _error = installmentsStrings(context, 'validationTotal');
        return;
      }
      final statementDate = instalmentTypedDay(_date.text);
      if (statementDate == null) {
        _error = installmentsStrings(context, 'validationStatementDate');
        return;
      }
      if (_rows.isEmpty) {
        _error = installmentsStrings(context, 'validationStatement');
        return;
      }
      final rows = <Map<String, Object?>>[];
      for (final row in _rows) {
        final amount = parseAmount(
          row.amount.text,
          'IRR',
          0,
          IrrUnit.fromKey(_unit),
        );
        final due = instalmentTypedDay(row.due.text);
        final deadline = row.deadline.text.trim().isEmpty
            ? null
            : instalmentTypedDay(row.deadline.text);
        if (amount == null || amount <= 0) {
          _error = installmentsStrings(context, 'validationRowAmount');
          return;
        }
        if (due == null ||
            (row.deadline.text.trim().isNotEmpty && deadline == null)) {
          _error = installmentsStrings(context, 'validationDates');
          return;
        }
        if (deadline != null && deadline.isBefore(due)) {
          _error = installmentsStrings(context, 'validationDeadline');
          return;
        }
        rows.add({
          'id': row.id,
          'amountRial': '$amount',
          'due': instalmentDayKey(due),
          if (deadline != null) 'deadline': instalmentDayKey(deadline),
        });
      }
      final sum = rows.fold(
        BigInt.zero,
        (sum, r) => sum + BigInt.parse(r['amountRial'] as String),
      );
      if (sum != total) {
        _error = installmentsStrings(context, 'validationRows');
        return;
      }
      final body = {
        ...?widget.existing?.raw,
        'v': 1,
        'kind': 'statement',
        'provider': _provider,
        'title': title,
        'totalRial': total.toString(),
        'unit': _unit,
        'statementDate': instalmentDayKey(statementDate),
        'orderNumber': _order.text.trim(),
        'note': _note.text.trim(),
        'receiptRef': _receipt.text.trim(),
        'archived': widget.existing?.archived ?? false,
        'mode': _mode,
        'linkedPurchaseIds': _linked.toList(),
        'rows': rows,
        'events': [
          if (widget.existing?.raw['events'] case final List<Object?> rawEvents)
            ...rawEvents,
        ],
        'remind': widget.existing?.remind ?? false,
        'reminderDays': widget.existing?.raw['reminderDays'] ?? [0, 2],
        'remindDeadline': widget.existing?.remindDeadline ?? false,
        'privateAlert': widget.existing?.privateAlert ?? false,
      };
      final id = widget.existing?.id ?? widget.store.newId();
      await _repo.save(
        InstalmentRecord(id, 'statement', body),
        expected: widget.existing?.raw,
        l10n: AppLocalizations.of(context),
      );
      await _draft?.clear();
      if (!mounted) return;
      if (!_repo.lastReminderOk) {
        nexShowBanner(
          context,
          message: installmentsStrings(context, 'reminderFailed'),
          kind: NexBannerKind.failed,
        );
      }
      Navigator.of(context).pop();
    } on InstallmentFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = installmentsStrings(context, switch (error.code) {
            'conflict' => 'validationConflict',
            'linked' => 'validationLinked',
            'rows' => 'validationRows',
            _ => 'saveFailed',
          });
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = installmentsStrings(context, 'saveFailed'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(
        title: Text(s(context, 'addStatement')),
        actions: const [InstallmentPrivacyButton()],
      ),
      body: _failed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: s(context, 'readError'),
              action: TextButton(
                onPressed: () {
                  setState(() => _failed = false);
                  unawaited(_loadPurchases());
                },
                child: Text(s(context, 'retry')),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.xl + nexBottomInset(context),
              ),
              children: [
                InstallmentChoices(
                  values: const ['snappay', 'digipay', 'torobpay', 'other'],
                  value: _provider,
                  prefix: 'provider',
                  onChanged: (v) {
                    setState(() => _provider = v);
                    _draft?.changed();
                  },
                ),
                const SizedBox(height: NexSpacing.md),
                NexTextField(
                  key: const ValueKey('statement-title'),
                  controller: _title,
                  maxLength: 120,
                  onChanged: (_) => _draft?.changed(),
                  decoration: InputDecoration(
                    labelText: s(context, 'statementTitle'),
                    hintText: s(context, 'statementTitleHint'),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                InstallmentChoices(
                  values: const ['toman', 'rial'],
                  value: _unit,
                  onChanged: (v) {
                    final total = _amount;
                    final rows = [
                      for (final row in _rows)
                        parseAmount(
                          row.amount.text,
                          'IRR',
                          0,
                          IrrUnit.fromKey(_unit),
                        ),
                    ];
                    setState(() {
                      _unit = v;
                      if (total != null) _total.text = _edit(total);
                      for (final (index, row) in _rows.indexed) {
                        final rial = rows[index];
                        if (rial != null) {
                          row.amount.text = _edit(BigInt.from(rial));
                        }
                      }
                    });
                    _draft?.changed();
                  },
                ),
                const SizedBox(height: NexSpacing.sm),
                InstallmentAmountField(
                  fieldKey: const ValueKey('statement-total'),
                  controller: _total,
                  label: s(context, 'statementTotal'),
                  unit: _unit,
                  onChanged: () => _draft?.changed(),
                ),
                const SizedBox(height: NexSpacing.sm),
                InstallmentDateField(
                  fieldKey: const ValueKey('statement-date'),
                  controller: _date,
                  label: s(context, 'statementDate'),
                  onChanged: () => _draft?.changed(),
                ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  s(context, 'statementMode'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: NexSpacing.xs),
                InstallmentChoices(
                  values: const ['debt', 'reconcile'],
                  value: _mode,
                  prefix: 'mode',
                  onChanged: (v) {
                    setState(() => _mode = v);
                    _draft?.changed();
                  },
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  s(
                    context,
                    _mode == 'debt' ? 'modeDebtHint' : 'modeReconcileHint',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  s(context, 'schedulePreview'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: NexSpacing.xs),
                NexPanel(
                  child: Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, row) in _rows.indexed)
                          InstallmentRowCard(
                            key: ValueKey('statement-row-$index'),
                            index: index,
                            row: row,
                            unit: _unit,
                            onChanged: () {
                              _draft?.changed();
                              setState(() {});
                            },
                            onRemove: _rows.length > 1
                                ? () {
                                    row.dispose();
                                    _rows.remove(row);
                                    _draft?.changed();
                                    setState(() {});
                                  }
                                : null,
                          ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            key: const ValueKey('statement-add-row'),
                            onPressed: () {
                              _rows.add(
                                InstallmentRowDraft(
                                  widget.store.newId(),
                                  '',
                                  _date.text,
                                  '',
                                ),
                              );
                              _draft?.changed();
                              setState(() {});
                            },
                            icon: const Icon(Icons.add),
                            label: Text(s(context, 'addRow')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  s(context, 'linkedPurchases'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  s(context, 'statementLinkHint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_purchases.isEmpty)
                  Text(s(context, 'noLinkedPurchases'))
                else
                  for (final purchase in _purchases)
                    CheckboxListTile(
                      key: ValueKey('statement-link-${purchase.id}'),
                      contentPadding: EdgeInsets.zero,
                      value: _linked.contains(purchase.id),
                      title: Text(
                        purchase.title.isEmpty
                            ? instalmentProviderName(context, purchase.provider)
                            : purchase.title,
                      ),
                      subtitle: Text(
                        instalmentProviderName(context, purchase.provider),
                      ),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _linked.add(purchase.id);
                          } else {
                            _linked.remove(purchase.id);
                          }
                        });
                        _draft?.changed();
                      },
                    ),
                const SizedBox(height: NexSpacing.md),
                NexMoreDetails(
                  open: _detailsOpen,
                  onChanged: (v) => setState(() => _detailsOpen = v),
                  title: s(context, 'note'),
                  hint: s(context, 'optional'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NexTextField(
                        controller: _order,
                        decoration: InputDecoration(
                          labelText:
                              '${s(context, 'orderNumber')} (${s(context, 'optional')})',
                        ),
                        onChanged: (_) => _draft?.changed(),
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      NexTextField(
                        controller: _note,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText:
                              '${s(context, 'note')} (${s(context, 'optional')})',
                        ),
                        onChanged: (_) => _draft?.changed(),
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      NexTextField(
                        controller: _receipt,
                        minLines: 1,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText:
                              '${s(context, 'receiptRef')} (${s(context, 'optional')})',
                          helperText: s(context, 'receiptHint'),
                          helperMaxLines: 3,
                        ),
                        onChanged: (_) => _draft?.changed(),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: NexSpacing.md,
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                const SizedBox(height: NexSpacing.md),
                FilledButton.icon(
                  key: const ValueKey('statement-save'),
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check),
                  label: Text(s(context, 'save')),
                ),
              ],
            ),
    );
  }

  bool _detailsOpen = false;
}
