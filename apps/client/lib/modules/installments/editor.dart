import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'model.dart';
import 'money_format.dart';
import 'irr_unit.dart';
import 'number_input.dart';
import 'privacy.dart';
import 'repository.dart';
import 'schedule.dart';
import 'strings.dart';
import 'widgets.dart';
import 'editor_widgets.dart';

/// The purchase editor: the minimum first, the schedule preview in the
/// middle, and everything optional behind one button. The preview is the
/// record: every row can be changed before it is saved.
class InstallmentEditor extends StatefulWidget {
  const InstallmentEditor({
    super.key,
    required this.store,
    this.existing,
    this.now,
  });
  final NexModuleStore store;
  final InstalmentRecord? existing;
  final DateTime? now;
  @override
  State<InstallmentEditor> createState() => _InstallmentEditorState();
}

class _InstallmentEditorState extends State<InstallmentEditor> {
  late final _repo = InstallmentRepository(widget.store);
  late final DateTime _today = widget.now ?? DateTime.now();
  final _title = TextEditingController();
  final _total = NexMoneyController();
  final _purchaseDate = TextEditingController();
  final _order = TextEditingController();
  final _seller = TextEditingController();
  final _note = TextEditingController();
  final _receipt = TextEditingController();
  final _down = NexMoneyController();
  final _count = TextEditingController(text: '4');
  final _firstDue = TextEditingController();
  final _rows = <InstallmentRowDraft>[];
  String _provider = 'digipay', _unit = 'toman', _mode = 'monthly';
  bool _downOutside = false, _firstPaid = false, _rowsTouched = false;
  bool _remind = false, _remindDeadline = false, _privateAlert = false;
  Set<int> _days = {0, 2};
  bool _saving = false, _failed = false;
  String? _error;
  NexModuleFormDraft? _draft;

  InstalmentRecord? get _existing => widget.existing;
  bool get _locked =>
      (_existing?.events.isNotEmpty ?? false) && _existing != null;

  @override
  void initState() {
    super.initState();
    final existing = _existing;
    if (existing != null) {
      _title.text = existing.title;
      _total.text = _edit(existing.total ?? BigInt.zero);
      _provider = existing.provider;
      _unit = existing.unit;
      _mode = existing.scheduleMode.isEmpty ? 'monthly' : existing.scheduleMode;
      _purchaseDate.text = existing.raw['purchaseDate'] as String? ?? '';
      _order.text = existing.raw['orderNumber'] as String? ?? '';
      _seller.text = existing.raw['seller'] as String? ?? '';
      _note.text = existing.raw['note'] as String? ?? '';
      _receipt.text = existing.raw['receiptRef'] as String? ?? '';
      _downOutside = (existing.downPayment ?? BigInt.zero) > BigInt.zero;
      _down.text = _edit(existing.downPayment ?? BigInt.zero);
      final firstRow = existing.rows.firstOrNull;
      _firstPaid =
          firstRow != null &&
          existing.events.any(
            (e) => e.id == 'first:${firstRow.id}' && e.confirmed,
          );
      _remind = existing.remind;
      _remindDeadline = existing.remindDeadline;
      _privateAlert = existing.privateAlert;
      final days = existing.raw['reminderDays'];
      if (days is List) {
        _days = {
          for (final d in days)
            if (d is int) d,
        };
      }
      _count.text = '${existing.rows.length}';
      _firstDue.text = existing.rows.isEmpty
          ? ''
          : instalmentDayKey(existing.rows.first.due!);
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
      _firstDue.text = instalmentDayKey(DateTime.now());
      _purchaseDate.text = instalmentDayKey(DateTime.now());
    }
    _draft = NexModuleFormDraft(
      widget.store,
      'purchase:${_existing?.id ?? 'new'}',
      _existing?.raw ?? const {'v': 1, 'kind': 'purchase'},
      {
        'title': _title,
        'total': _total,
        'purchaseDate': _purchaseDate,
        'order': _order,
        'seller': _seller,
        'note': _note,
        'receipt': _receipt,
        'down': _down,
        'count': _count,
        'firstDue': _firstDue,
      },
      () => {
        'provider': _provider,
        'unit': _unit,
        'mode': _mode,
        'downOutside': _downOutside,
        'firstPaid': _firstPaid,
        'remind': _remind,
        'remindDeadline': _remindDeadline,
        'privateAlert': _privateAlert,
        'days': _days.toList(),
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
    if (_existing == null) unawaited(_loadDraft());
  }

  Future<void> _loadDraft() async {
    final body = await _draft?.load();
    if (body == null || !mounted) return;
    _draft?.apply(body);
    final extra = body;
    _provider = extra['provider'] as String? ?? _provider;
    _unit = extra['unit'] as String? ?? _unit;
    _mode = extra['mode'] as String? ?? _mode;
    _downOutside = extra['downOutside'] == true;
    _firstPaid = extra['firstPaid'] == true;
    _remind = extra['remind'] == true;
    _remindDeadline = extra['remindDeadline'] == true;
    _privateAlert = extra['privateAlert'] == true;
    final days = extra['days'];
    if (days is List) {
      _days = {
        for (final d in days)
          if (d is int) d,
      };
    }
    final rows = extra['rows'];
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
    _draft?.start();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _draft?.close();
    for (final row in _rows) {
      row.dispose();
    }
    _title.dispose();
    _total.dispose();
    _purchaseDate.dispose();
    _order.dispose();
    _seller.dispose();
    _note.dispose();
    _receipt.dispose();
    _down.dispose();
    _count.dispose();
    _firstDue.dispose();
    super.dispose();
  }

  String _edit(BigInt rial) {
    final value = int.tryParse(rial.toString());
    return value == null
        ? rial.toString()
        : amountInput(value, 'IRR', 0, IrrUnit.fromKey(_unit));
  }

  BigInt? _amount(TextEditingController c) {
    final value = parseAmount(c.text, 'IRR', 0, IrrUnit.fromKey(_unit));
    return value == null ? null : BigInt.from(value);
  }

  void _touch() => _draft?.changed();

  void _changed() {
    _draft?.changed();
    if (!_rowsTouched && _existing == null) unawaited(_rebuild());
  }

  Future<void> _rebuild() async {
    final total = _amount(_total);
    // Persian digits count too: a «۴» typed on a Persian keyboard is a four,
    // not a reason to stop rebuilding the schedule.
    final count = int.tryParse(
      normalizeNumber(_count.text).replaceAll(RegExp('[^0-9]'), ''),
    );
    final first = instalmentTypedDay(_firstDue.text);
    if (total == null || count == null || count < 1 || first == null) return;
    final down = _downOutside ? _amount(_down) : BigInt.zero;
    if (down == null) {
      _error = installmentsStrings(context, 'validationDownPayment');
      return;
    }
    final built = buildSchedule(
      ScheduleInput(
        totalRial: total,
        count: count,
        firstDue: first,
        mode: _mode,
        downPaymentRial: down,
        firstPaid: _firstPaid,
      ),
      (i) => _rows.length > i ? _rows[i].id : 'row-$i-${widget.store.newId()}',
    );
    if (built.isEmpty) return;
    for (final row in _rows) {
      row.dispose();
    }
    _rows.clear();
    for (final row in built) {
      _rows.add(
        InstallmentRowDraft(
          row.id,
          _edit(row.amountRial),
          instalmentDayKey(row.due!),
          '',
        ),
      );
    }
    if (mounted) setState(() {});
  }

  Map<String, Object?>? _body() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _error = installmentsStrings(context, 'validationTitle');
      return null;
    }
    final total = _amount(_total);
    if (total == null || total <= BigInt.zero) {
      _error = installmentsStrings(context, 'validationTotal');
      return null;
    }
    final purchaseDateText = _purchaseDate.text.trim();
    final purchaseDate = instalmentTypedDay(purchaseDateText);
    if (purchaseDateText.isNotEmpty && purchaseDate == null) {
      _error = installmentsStrings(context, 'validationPurchaseDate');
      return null;
    }
    // The first due date is a visible field of this form; an impossible one
    // must stop the save, not fall back to the schedule built before it.
    if (instalmentTypedDay(_firstDue.text) == null) {
      _error = installmentsStrings(context, 'validationDates');
      return null;
    }
    if (_rows.isEmpty) {
      _error = installmentsStrings(context, 'validationRows');
      return null;
    }
    final rows = <Map<String, Object?>>[];
    for (final row in _rows) {
      final amount = _amount(row.amount);
      final due = instalmentTypedDay(row.due.text);
      final deadline = row.deadline.text.trim().isEmpty
          ? null
          : instalmentTypedDay(row.deadline.text);
      if (amount == null || amount <= BigInt.zero) {
        _error = installmentsStrings(context, 'validationRowAmount');
        return null;
      }
      if (due == null) {
        _error = installmentsStrings(context, 'validationDates');
        return null;
      }
      if (row.deadline.text.trim().isNotEmpty && deadline == null) {
        _error = installmentsStrings(context, 'validationDates');
        return null;
      }
      if (deadline != null && deadline.isBefore(due)) {
        _error = installmentsStrings(context, 'validationDeadline');
        return null;
      }
      rows.add({
        'id': row.id,
        'amountRial': amount.toString(),
        'due': instalmentDayKey(due),
        if (deadline != null) 'deadline': instalmentDayKey(deadline),
      });
    }
    final down = _downOutside ? _amount(_down) : BigInt.zero;
    if (down == null) {
      _error = installmentsStrings(context, 'validationDownPayment');
      return null;
    }
    final rowsSum = rows.fold(
      BigInt.zero,
      (sum, r) => sum + BigInt.parse(r['amountRial'] as String),
    );
    if (rowsSum + down != total) {
      _error = installmentsStrings(context, 'validationRows');
      return null;
    }
    final rawEvents = _existing?.raw['events'];
    final events = <Map<String, Object?>>[
      if (rawEvents is List)
        for (final e in rawEvents)
          if (e is Map)
            {
              for (final key in e.keys)
                if (key is String) key: e[key],
            },
    ];
    if (_firstPaid) {
      final firstId = 'first:${rows.first['id']}';
      final existingFirst = events
          .where((e) => e['id'] == firstId && e['voided'] != true)
          .firstOrNull;
      final rowAmount = rows.first['amountRial'] as String;
      if (existingFirst == null) {
        events.add({
          'id': firstId,
          'rowId': rows.first['id'],
          'kind': 'payment',
          'day': instalmentDayKey(purchaseDate ?? _today),
          'amountRial': rowAmount,
          'pending': false,
          'voided': false,
          'note': '',
          'receiptRef': '',
        });
      } else if (existingFirst['amountRial'] != rowAmount) {
        _error = installmentsStrings(context, 'scheduleLocked');
        return null;
      }
    }
    return {
      ...?_existing?.raw,
      'v': 1,
      'kind': 'purchase',
      'provider': _provider,
      'title': title,
      'totalRial': total.toString(),
      'unit': _unit,
      'purchaseDate': purchaseDate == null
          ? ''
          : instalmentDayKey(purchaseDate),
      'orderNumber': _order.text.trim(),
      'seller': _seller.text.trim(),
      'note': _note.text.trim(),
      'receiptRef': _receipt.text.trim(),
      'archived': _existing?.archived ?? false,
      'rows': rows,
      'events': events,
      'downPaymentRial': down.toString(),
      'firstPaid': _firstPaid,
      'scheduleMode': _mode,
      'remind': _remind,
      'reminderDays': (_days.isEmpty ? {0} : _days).toList()..sort(),
      'remindDeadline': _remindDeadline,
      'privateAlert': _privateAlert,
    };
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final body = _body();
      if (body == null) return;
      final id = _existing?.id ?? widget.store.newId();
      final record = InstalmentRecord(id, 'purchase', body);
      await _repo.save(
        record,
        expected: _existing?.raw,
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
      Navigator.of(context).pop(record);
    } on InstallmentFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = installmentsStrings(context, switch (error.code) {
            'conflict' => 'validationConflict',
            'rows' => 'validationRows',
            'overpay' => 'validationOverpay',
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
        title: Text(
          s(context, _existing == null ? 'addPurchase' : 'editSchedule'),
        ),
        actions: const [InstallmentPrivacyButton()],
      ),
      body: _failed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: s(context, 'readError'),
              action: TextButton(
                onPressed: () => setState(() => _failed = false),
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
                  onChanged: (v) => setState(() => _provider = v),
                ),
                const SizedBox(height: NexSpacing.md),
                NexTextField(
                  key: const ValueKey('installments-title'),
                  controller: _title,
                  minLines: 1,
                  maxLines: 2,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: s(context, 'purchaseTitle'),
                    hintText: s(context, 'purchaseTitleHint'),
                    counterText: '',
                  ),
                  onChanged: (_) => _touch(),
                ),
                const SizedBox(height: NexSpacing.md),
                InstallmentChoices(
                  values: const ['toman', 'rial'],
                  value: _unit,
                  onChanged: (v) {
                    final total = _amount(_total);
                    final down = _amount(_down);
                    final rows = [for (final row in _rows) _amount(row.amount)];
                    setState(() {
                      _unit = v;
                      if (total != null) _total.text = _edit(total);
                      if (down != null) _down.text = _edit(down);
                      for (final (index, row) in _rows.indexed) {
                        final rial = rows[index];
                        if (rial != null) row.amount.text = _edit(rial);
                      }
                    });
                  },
                ),
                const SizedBox(height: NexSpacing.sm),
                InstallmentAmountField(
                  fieldKey: const ValueKey('installments-total'),
                  controller: _total,
                  label: s(context, 'total'),
                  unit: _unit,
                  onChanged: _changed,
                ),
                const SizedBox(height: NexSpacing.md),
                InstallmentDateField(
                  fieldKey: const ValueKey('installments-first-due'),
                  controller: _firstDue,
                  label: s(context, 'firstDue'),
                  onChanged: _changed,
                ),
                const SizedBox(height: NexSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: NexTextField(
                        key: const ValueKey('installments-count'),
                        controller: _count,
                        keyboardType: TextInputType.number,
                        maxLength: 3,
                        decoration: InputDecoration(
                          labelText: s(context, 'count'),
                          counterText: '',
                        ),
                        onChanged: (_) => _changed(),
                        enabled: !_locked,
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: InstallmentChoices(
                        values: const ['monthly', 'monthEnd', 'manual'],
                        value: _mode,
                        onChanged: _locked
                            ? null
                            : (v) {
                                setState(() => _mode = v);
                                _changed();
                              },
                      ),
                    ),
                  ],
                ),
                if (_locked)
                  Text(
                    s(context, 'scheduleLocked'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: NexSpacing.sm),
                SwitchListTile(
                  key: const ValueKey('installments-down-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(s(context, 'downPaymentOutside')),
                  subtitle: Text(s(context, 'downPaymentHint')),
                  value: _downOutside,
                  onChanged: (v) {
                    setState(() => _downOutside = v);
                    _changed();
                  },
                ),
                if (_downOutside)
                  InstallmentAmountField(
                    fieldKey: const ValueKey('installments-down'),
                    controller: _down,
                    label: s(context, 'downPayment'),
                    unit: _unit,
                    onChanged: _changed,
                  ),
                SwitchListTile(
                  key: const ValueKey('installments-first-paid'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(s(context, 'downPaymentFirstPaid')),
                  subtitle: Text(
                    s(
                      context,
                      _downOutside && _firstPaid ? 'bothHint' : 'firstPaidHint',
                    ),
                  ),
                  value: _firstPaid,
                  onChanged: _locked
                      ? null
                      : (v) {
                          setState(() => _firstPaid = v);
                          _changed();
                        },
                ),
                const SizedBox(height: NexSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s(context, 'schedulePreview'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('installments-rebuild'),
                      onPressed: _locked ? null : _rebuild,
                      child: Text(s(context, 'manual')),
                    ),
                  ],
                ),
                ScheduleSummary(
                  rows: _rows,
                  total: _amount(_total) ?? BigInt.zero,
                  down: _downOutside
                      ? (_amount(_down) ?? BigInt.zero)
                      : BigInt.zero,
                  unit: _unit,
                ),
                for (final (index, row) in _rows.indexed)
                  InstallmentRowCard(
                    key: ValueKey('installments-row-$index'),
                    index: index,
                    row: row,
                    unit: _unit,
                    onChanged: () {
                      _rowsTouched = true;
                      _draft?.changed();
                      setState(() {});
                    },
                    onRemove: _rows.length > 1 && !_locked
                        ? () {
                            row.dispose();
                            _rows.remove(row);
                            _rowsTouched = true;
                            _draft?.changed();
                            setState(() {});
                          }
                        : null,
                  ),
                TextButton.icon(
                  key: const ValueKey('installments-add-row'),
                  onPressed: _locked
                      ? null
                      : () {
                          _rows.add(
                            InstallmentRowDraft(
                              widget.store.newId(),
                              '',
                              _firstDue.text,
                              '',
                            ),
                          );
                          _rowsTouched = true;
                          _draft?.changed();
                          setState(() {});
                        },
                  icon: const Icon(Icons.add),
                  label: Text(s(context, 'addRow')),
                ),
                const SizedBox(height: NexSpacing.md),
                NexMoreDetails(
                  open: _detailsOpen,
                  toggleKey: const ValueKey('installments-purchase-details'),
                  onChanged: (v) => setState(() => _detailsOpen = v),
                  title: s(context, 'purchaseDate'),
                  hint: s(context, 'optional'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InstallmentDateField(
                        fieldKey: const ValueKey('installments-purchase-date'),
                        controller: _purchaseDate,
                        label: s(context, 'purchaseDate'),
                        onChanged: _changed,
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      NexTextField(
                        controller: _seller,
                        decoration: InputDecoration(
                          labelText:
                              '${s(context, 'seller')} (${s(context, 'optional')})',
                        ),
                        onChanged: (_) => _touch(),
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      NexTextField(
                        controller: _order,
                        decoration: InputDecoration(
                          labelText:
                              '${s(context, 'orderNumber')} (${s(context, 'optional')})',
                        ),
                        onChanged: (_) => _touch(),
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
                        onChanged: (_) => _touch(),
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
                        onChanged: (_) => _touch(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                InstallmentReminderFields(
                  remind: _remind,
                  days: _days,
                  remindDeadline: _remindDeadline,
                  privateAlert: _privateAlert,
                  onChanged: () => _draft?.changed(),
                  onRemind: (v) => setState(() => _remind = v),
                  onDays: (v) => setState(() => _days = v),
                  onDeadline: (v) => setState(() => _remindDeadline = v),
                  onPrivate: (v) => setState(() => _privateAlert = v),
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
                  key: const ValueKey('installments-save'),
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
