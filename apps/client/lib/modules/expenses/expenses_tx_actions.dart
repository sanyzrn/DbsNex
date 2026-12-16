part of 'expenses_editors.dart';

extension _ExpensesTxActions on _ExpensesTxEditorSheetState {
  ExpenseAmountResult get _parsed => parseExpenseAmount(_amount.text, _unit);

  /// The typed civil day, or null while the text is not one yet.
  DateTime? get _typedDay => LocalValues.day(_dateText.text);

  /// The text the field opens with: the stored day for a readable record,
  /// today for a new payment, and nothing for an incomplete one, whose
  /// missing date must be chosen explicitly.
  String _initialDateText() {
    final existing = widget.existing;
    if (existing == null) return expensesDateEntryText(_date);
    if (existing.source == null ||
        LocalValues.stamp(existing.source!['date']) != null) {
      return expensesDateEntryText(existing.date);
    }
    return '';
  }

  /// A resumed draft's date state: the raw typed text when the draft kept
  /// one, else the day it stored — never a day the record lacks.
  void _resumeDate(Map<String, Object?> body) {
    final stamp = LocalValues.stamp(body['date']);
    if (stamp != null) _date = stamp.toLocal();
    final text = body['dateText'];
    if (text is String) {
      _dateText.text = text;
    } else if (stamp != null && body['dateConfirmed'] == true) {
      _dateText.text = expensesDateEntryText(_date);
    }
  }

  /// Quiet while a person is mid-thought; loud when the field is empty (the
  /// missing date must be chosen explicitly — the incomplete record's own
  /// state) or after Save was refused.
  String? _dateError(BuildContext context) =>
      _dateText.text.isEmpty || (_showErrors && _typedDay == null)
      ? expenseStrings(context, 'dateRequired')
      : null;

  /// A day typed (or picked on the calendar) composes with the time that is
  /// already set, so changing the date never drops the clock. Heard through
  /// the controller, so a day the shared calendar button writes in counts as
  /// a change too.
  void _dateChanged() {
    if (!mounted) return;
    final day = _typedDay;
    if (day != null) {
      _date = DateTime(day.year, day.month, day.day, _date.hour, _date.minute);
    }
    _markDirty();
  }

  Future<void> _save() async {
    final day = _typedDay;
    if (day == null) {
      _paint(() => _showErrors = true);
      NexBannerHost.of(context)
          ?.show(message: expenseStrings(context, 'dateRequired'));
      return;
    }

    final result = _parsed;
    if (result.error != null || result.rials == null) {
      _paint(() => _showErrors = true); // says why Save was refused
      return;
    }
    if (_saving) return;
    _paint(() => _saving = true);
    final tx = ExpenseTx(
      id: _draft.recordId,
      type: _type,
      amountRial: result.rials!,
      date: DateTime(day.year, day.month, day.day, _date.hour, _date.minute),
      categoryId: _categoryId,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
      account: _account.text.trim().isEmpty ? null : _account.text.trim(),
      // Correcting a payment that came from a recurring template keeps its
      // link, so the month stays written down.
      templateId: widget.existing?.templateId,
      period: widget.existing?.period,
    );
    try {
      if (!await _draft.finish()) throw StateError('Draft flush failed');
      try {
        await widget.controller.saveTx(
          tx,
          existing: widget.existing,
          draftId: _draft.draftId,
          warnIfDuplicate: widget.existing == null,
        );
      } on PossibleExpenseDuplicate catch (warning) {
        if (!mounted) return;
        _paint(() => _confirmingDuplicate = true);
        final confirmed = await _confirmPossibleDuplicate(warning.match);
        if (!confirmed) {
          _draft.resume();
          return;
        }
        if (!mounted) return;
        _paint(() => _confirmingDuplicate = false);
        await widget.controller.saveTx(tx, draftId: _draft.draftId);
      }
      try {
        await widget.controller.rememberUnit(_unit);
      } catch (_) {
        /* A saved payment remains saved even if the unit fails to stick. */
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      _draft.resume();
      _draft.writeFailed = true;
      if (mounted) expenseWriteFailure(context);
    } finally {
      if (mounted) {
        _paint(() {
          _confirmingDuplicate = false;
          _saving = false;
        });
      }
    }
  }

  Future<bool> _confirmPossibleDuplicate(ExpenseTx match) async {
    final s = expenseStrings;
    final date = nexReadableDate(
      match.date,
      solar: NexModuleCalendar.solarOf(context),
      persian: NexModuleStrings.persian(context),
      time: true,
    );
    return await nexShowDialog<bool>(
          context: context,
          builder: (dialogContext) => NexAlertDialog(
            title: Text(s(dialogContext, 'possibleDuplicateTitle')),
            content: NexDialogBody(
              child: Text(
                s(dialogContext, 'possibleDuplicateBody', {'date': date}),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(s(dialogContext, 'cancel')),
              ),
              FilledButton(
                key: const ValueKey('expenses-save-anyway'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(s(dialogContext, 'saveAnyway')),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// Writes the payment in the form again, today — «same again» for the
  /// taxi, the bread, the coffee. A new record with its own id, no link to a
  /// recurring template: it is not this month's occurrence of anything.
  Future<void> _duplicate() async {
    if (widget.existing == null || _saving) return;
    final result = _parsed;
    if (result.error != null || result.rials == null) {
      _paint(() => _showErrors = true);
      return;
    }
    _paint(() => _saving = true);
    final messenger = NexBannerHost.of(context);
    final message = expenseStrings(context, 'duplicatedTx');
    final undoLabel = expenseStrings(context, 'undo');
    final undoFailure = expenseStrings(context, 'undoFailed');
    final controller = widget.controller;
    try {
      if (!await _draft.finish()) throw StateError('Draft flush failed');
      final edited = ExpenseTx(
        id: widget.existing!.id,
        type: _type,
        amountRial: result.rials!,
        date: _date,
        categoryId: _categoryId,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
        account: _account.text.trim().isEmpty ? null : _account.text.trim(),
      );
      final copy = await controller.duplicateTx(
        edited,
        draftId: _draft.draftId,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ExpensesUndo.offer(
        messenger,
        message: message,
        undoLabel: undoLabel,
        failureMessage: undoFailure,
        restore: copy.undo,
      );
    } catch (_) {
      _draft.resume();
      _draft.writeFailed = true;
      if (mounted) expenseWriteFailure(context);
    } finally {
      if (mounted) _paint(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null || _saving) return;
    final answer = await nexShowDialog<String>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(expenseStrings(context, 'deleteTxTitle')),
        content: NexDialogBody(
          child: Text(expenseStrings(context, 'deleteTxBody')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(expenseStrings(context, 'cancel')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            child: Text(expenseStrings(context, 'delete')),
          ),
        ],
      ),
    );
    if (answer != 'delete' || !mounted) return;
    _paint(() => _saving = true);
    // The messenger and the words are captured while the sheet is still
    // mounted: this context does not outlive the route about to pop.
    final messenger = NexBannerHost.of(context);
    final message = expenseStrings(context, 'deletedTx');
    final undoLabel = expenseStrings(context, 'undo');
    final undoFailure = expenseStrings(context, 'undoFailed');
    final controller = widget.controller;
    try {
      if (!await _draft.finish()) throw StateError('Draft flush failed');
      await controller.deleteTx(existing.id);
      if (mounted) {
        Navigator.pop(context);
        ExpensesUndo.offer(
          messenger,
          message: message,
          undoLabel: undoLabel,
          failureMessage: undoFailure,
          restore: () => controller.restoreTx(existing),
        );
      }
    } catch (_) {
      _draft.resume();
      _draft.writeFailed = true;
      if (mounted) expenseWriteFailure(context);
    } finally {
      if (mounted) _paint(() => _saving = false);
    }
  }

  Future<void> _pickTime() async {
    // The app's time picker, as every other module uses: the same dial,
    // digits and 24-hour rule, where the raw dialog took the platform's.
    final picked = await nexPickModuleTime(
      context,
      initial: TimeOfDay.fromDateTime(_date),
    );
    if (picked == null || !mounted) return;
    _paint(() {
      _date = DateTime(
        _date.year,
        _date.month,
        _date.day,
        picked.hour,
        picked.minute,
      );
    });
    _markDirty();
  }

  Future<void> _confirmDiscard() async {
    if (_saving) return;
    await confirmExpensesDiscard(
      context,
      discard: _draft.draft.clear,
      keepDraft: () => _draft.finish(),
    );
  }
}
