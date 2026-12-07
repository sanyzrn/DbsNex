import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'count_stepper.dart';
import 'editor_sections.dart';
import 'editor_widgets.dart';
import 'model.dart';
import 'money_format.dart';
import 'irr_unit.dart';
import 'number_input.dart';
import 'privacy.dart';
import 'provider_picker.dart';
import 'repository.dart';
import 'schedule.dart';
import 'settings.dart';
import 'strings.dart';

/// The base a new-purchase draft is checked against, shared with the
/// dashboard's "continue or start fresh" offer so the two can never
/// disagree about whether a draft is restorable.
const instalmentNewPurchaseBase = {'v': 1, 'kind': 'purchase'};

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
  final _firstDue = TextEditingController();
  final _rows = <InstallmentRowDraft>[];
  final _rowKeys = <String, GlobalKey>{};
  List<InstalmentCustomProvider> _managedProviders = const [];
  String _provider = 'digipay', _unit = 'toman', _mode = 'monthly';
  String _providerName = '', _providerCustomId = '';
  int _countValue = 4;
  bool _downOutside = false, _firstPaid = false, _rowsTouched = false;
  bool _remind = false, _remindDeadline = false, _privateAlert = false;
  Set<int> _days = {0, 2};
  bool _saving = false, _failed = false;
  late bool _initializing = _existing == null;
  String? _error;
  String? _invalidRowId;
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
      _providerName = existing.providerName.trim();
      _providerCustomId = existing.providerId.trim();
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
      _countValue = existing.rows.length.clamp(
        InstalmentCountStepper.minimum,
        InstalmentCountStepper.maximum,
      );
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
      // A fresh form starts from the module's own "today" — the same day the
      // schedule and the first-paid event are dated with.
      _firstDue.text = instalmentDayKey(_today);
      _purchaseDate.text = instalmentDayKey(_today);
    }
    _draft = NexModuleFormDraft(
      widget.store,
      'purchase:${_existing?.id ?? 'new'}',
      _existing?.raw ?? instalmentNewPurchaseBase,
      {
        'title': _title,
        'total': _total,
        'purchaseDate': _purchaseDate,
        'order': _order,
        'seller': _seller,
        'note': _note,
        'receipt': _receipt,
        'down': _down,
        'firstDue': _firstDue,
      },
      () => {
        'provider': _provider,
        'providerName': _providerName,
        'providerCustomId': _providerCustomId,
        'unit': _unit,
        'mode': _mode,
        'downOutside': _downOutside,
        'firstPaid': _firstPaid,
        'remind': _remind,
        'remindDeadline': _remindDeadline,
        'privateAlert': _privateAlert,
        'days': _days.toList(),
        'count': '$_countValue',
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
    if (_existing == null) {
      unawaited(_initNew());
    } else {
      _draft?.start();
      unawaited(_loadManagedProviders());
    }
  }

  /// A new form takes its unit from the module's Settings — the amounts
  /// themselves stay whole rials, and a draft saved earlier keeps the unit it
  /// was entered with.
  Future<void> _initNew() async {
    final settings = await readInstalmentSettings(widget.store);
    final body = await _draft?.load();
    if (!mounted) return;
    setState(() {
      _managedProviders = settings.providers;
      if (body == null) {
        _unit = settings.irrUnit.key;
      } else {
        _applyDraft(body);
      }
      _initializing = false;
    });
    _draft?.start();
    if (body != null && _rows.isEmpty) _rebuild();
  }

  Future<void> _loadManagedProviders() async {
    final settings = await readInstalmentSettings(widget.store);
    if (!mounted) return;
    setState(() => _managedProviders = settings.providers);
  }

  void _applyDraft(Map<String, Object?> extra) {
    _draft?.apply(extra);
    _provider = extra['provider'] as String? ?? _provider;
    _providerName = extra['providerName'] as String? ?? _providerName;
    _providerCustomId =
        extra['providerCustomId'] as String? ?? _providerCustomId;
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
    final count = extra['count'];
    if (count is int) {
      _countValue = count.clamp(
        InstalmentCountStepper.minimum,
        InstalmentCountStepper.maximum,
      );
    } else if (count is String) {
      final parsed = int.tryParse(
        normalizeNumber(count).replaceAll(RegExp('[^0-9]'), ''),
      );
      if (parsed != null) {
        _countValue = parsed.clamp(
          InstalmentCountStepper.minimum,
          InstalmentCountStepper.maximum,
        );
      }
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
    _rowsTouched = _rows.isNotEmpty;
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
    if (!_rowsTouched && _existing == null) _rebuild();
  }

  bool _rebuild() {
    final total = _amount(_total);
    final count = _countValue;
    final first = instalmentTypedDay(_firstDue.text);
    if (total == null || count < 1 || first == null || _mode == 'manual') {
      return false;
    }
    final down = _downOutside ? _amount(_down) : BigInt.zero;
    if (down == null) return false;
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
    if (built.isEmpty ||
        built.any((row) => instalmentDay(instalmentDayKey(row.due!)) == null)) {
      return false;
    }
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
    setState(() {
      _rowsTouched = false;
      _invalidRowId = null;
      _error = null;
    });
    _draft?.changed();
    return true;
  }

  /// Rebuilds from the settings above after confirming replacement of saved,
  /// restored, or hand-edited rows.
  Future<void> _regenerate() async {
    if (_locked) return;
    if ((_rowsTouched || _existing != null) && _rows.isNotEmpty) {
      final s = installmentsStrings;
      final confirmed = await nexShowDialog<bool>(
        context: context,
        builder: (dialogContext) => NexAlertDialog(
          title: Text(s(dialogContext, 'regenerateConfirmTitle')),
          content: NexDialogBody(
            child: Text(s(dialogContext, 'regenerateConfirmBody')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s(dialogContext, 'close')),
            ),
            TextButton(
              key: const ValueKey('installments-regenerate-ok'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s(dialogContext, 'regenerate')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    if (!_rebuild()) {
      setState(() => _error = installmentsStrings(context, 'regenerateFailed'));
    }
  }

  Map<String, Object?>? _body() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _error = installmentsStrings(context, 'validationTitle');
      return null;
    }
    final ownProviderName = _providerName.trim();
    if (_provider == 'other' && ownProviderName.length > 40) {
      _error = installmentsStrings(context, 'providerNameNeeded');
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
        _invalidRowId ??= row.id;
        return null;
      }
      if (due == null) {
        _error = installmentsStrings(context, 'validationDates');
        _invalidRowId ??= row.id;
        return null;
      }
      if (row.deadline.text.trim().isNotEmpty && deadline == null) {
        _error = installmentsStrings(context, 'validationDates');
        _invalidRowId ??= row.id;
        return null;
      }
      if (deadline != null && deadline.isBefore(due)) {
        _error = installmentsStrings(context, 'validationDeadline');
        _invalidRowId ??= row.id;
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
      'providerName': _provider == 'other' && ownProviderName.isNotEmpty
          ? ownProviderName
          : null,
      'providerId': _provider == 'other' && _providerCustomId.trim().isNotEmpty
          ? _providerCustomId.trim()
          : null,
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

  /// Takes the person to the first row that failed validation: the row
  /// opens, is marked, and scrolls into view. An error hidden inside a
  /// collapsed row is an error nobody can find.
  void _focusInvalidRow() {
    final rowId = _invalidRowId;
    if (rowId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = _rowKeys[rowId]?.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.3,
          duration: NexMotion.of(context, NexMotion.standard),
        );
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
      _invalidRowId = null;
    });
    try {
      final body = _body();
      if (body == null) {
        if (mounted) {
          setState(() {});
          _focusInvalidRow();
        }
        return;
      }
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
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : _failed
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
                InstalmentProviderField(
                  fieldKey: const ValueKey('installments-provider'),
                  label: s(context, 'purchaseProvider'),
                  value: InstalmentProviderChoice(
                    id: _provider,
                    name: _providerName,
                    customId: _providerCustomId,
                  ),
                  providers: _managedProviders,
                  onChanged: (choice) => setState(() {
                    _provider = choice.id;
                    _providerName = choice.name;
                    _providerCustomId = choice.customId;
                    _draft?.changed();
                  }),
                ),
                const SizedBox(height: NexSpacing.sm),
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
                // The unit is not a control here: it is a Settings choice
                // for new entries, and it is written next to every amount.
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
                  label: s(
                    context,
                    _mode == 'monthEnd' ? 'firstMonth' : 'firstDue',
                  ),
                  onChanged: _changed,
                ),
                const SizedBox(height: NexSpacing.md),
                InstalmentScheduleControls(
                  count: _countValue,
                  mode: _mode,
                  locked: _locked,
                  onCount: (value) {
                    setState(() => _countValue = value);
                    _changed();
                  },
                  onMode: (value) {
                    setState(() => _mode = value);
                    _changed();
                  },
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
                InstalmentSchedulePreview(
                  rows: _rows,
                  total: _amount(_total) ?? BigInt.zero,
                  down: _downOutside
                      ? (_amount(_down) ?? BigInt.zero)
                      : BigInt.zero,
                  unit: _unit,
                  locked: _locked,
                  invalidRowId: _invalidRowId,
                  keepsRows:
                      (_rowsTouched || _existing != null) && _rows.isNotEmpty,
                  rowKey: (id) => _rowKeys.putIfAbsent(
                    id,
                    () => GlobalKey<State<InstallmentRowCard>>(),
                  ),
                  onRegenerate: () => unawaited(_regenerate()),
                  onRowChanged: (row) {
                    _rowsTouched = true;
                    _draft?.changed();
                    setState(() {});
                  },
                  onRowRemoved: (row) {
                    row.dispose();
                    _rows.remove(row);
                    _rowsTouched = true;
                    _draft?.changed();
                    setState(() {});
                  },
                  onRowAdded: () {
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
                ),
                const SizedBox(height: NexSpacing.md),
                InstalmentPurchaseDetails(
                  open: _detailsOpen,
                  onToggle: (v) => setState(() => _detailsOpen = v),
                  purchaseDate: _purchaseDate,
                  seller: _seller,
                  order: _order,
                  note: _note,
                  receipt: _receipt,
                  onFieldChanged: _touch,
                  onDateChanged: _changed,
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
