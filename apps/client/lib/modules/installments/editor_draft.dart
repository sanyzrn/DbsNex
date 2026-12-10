part of 'editor.dart';

/// Draft loading, "start fresh" confirmation, and draft banner UI for the
/// purchase editor.
extension _InstallmentEditorDraft on _InstallmentEditorState {
  Future<void> _loadDraft() async {
    final settings = await readInstalmentSettings(widget.store);
    final body = await _draft.load();
    if (!mounted) return;
    _setEditorState(() {
      _managedProviders = settings.providers;
      _defaultUnit = settings.irrUnit.key;
      _initializing = false;
      if (_draft.loadFailed) return;
      if (body != null) {
        if (_existing == null) _restoredDraft = true;
        if (body['recordId'] case final String id
            when _existing == null && id.isNotEmpty) {
          _recordId = id;
        }
        _applyDraft(body);
      } else if (_existing == null) {
        _unit = settings.irrUnit.key;
      }
      _startFreshShown = _canStartFresh;
    });
    if (_draft.loadFailed) return;
    _draft.resume(markCurrentAsClean: true);
    if (_existing == null && body != null && _rows.isEmpty) _rebuild();
  }

  void _retryDraft() {
    _setEditorState(() => _initializing = true);
    unawaited(_loadDraft());
  }

  void _applyDraft(Map<String, Object?> extra) {
    _draft.apply(extra);
    _provider = extra['provider'] as String? ?? _provider;
    _providerName = extra['providerName'] as String? ?? _providerName;
    _providerCustomId =
        extra['providerCustomId'] as String? ?? _providerCustomId;
    _unit = extra['unit'] as String? ?? _unit;
    _mode = extra['mode'] as String? ?? _mode;
    _downOutside = extra['downOutside'] == true;
    _firstPaid = extra['firstPaid'] == true;
    if (widget.ownsDebt) {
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
    // Older drafts did not say whether their controls were ever applied.
    _schedulePending =
        _rowsTouched &&
        (extra['schedulePending'] as bool? ?? _legacyDraftNeedsDecision());
  }

  bool _legacyDraftNeedsDecision() {
    if (_countValue != _rows.length) return true;
    if (_mode == 'manual') return false;
    final first = instalmentTypedDay(_firstDue.text);
    if (first == null) return true;
    final generated = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(_countValue),
        count: _countValue,
        firstDue: first,
        mode: _mode,
      ),
      (index) => _rows[index].id,
    );
    return generated.length != _rows.length ||
        generated.indexed.any(
          (item) => item.$2.due != instalmentTypedDay(_rows[item.$1].due.text),
        );
  }

  bool get _canStartFresh {
    if (_existing != null || _initializing || _draft.loadFailed) return false;
    if (_restoredDraft) return true;
    final todayKey = instalmentDayKey(_today);
    return _title.text.trim().isNotEmpty ||
        _total.text.trim().isNotEmpty ||
        _order.text.trim().isNotEmpty ||
        _seller.text.trim().isNotEmpty ||
        _note.text.trim().isNotEmpty ||
        _receipt.text.trim().isNotEmpty ||
        _down.text.trim().isNotEmpty ||
        _rows.isNotEmpty ||
        _provider != 'digipay' ||
        _providerName.isNotEmpty ||
        _providerCustomId.isNotEmpty ||
        _mode != 'monthly' ||
        _countValue != 4 ||
        _downOutside ||
        _firstPaid ||
        _remind ||
        _remindDeadline ||
        _privateAlert ||
        instalmentDraftDayText(_firstDue.text) != todayKey ||
        instalmentDraftDayText(_purchaseDate.text) != todayKey;
  }

  void _syncStartFreshMenu() {
    final show = _canStartFresh;
    if (show != _startFreshShown && mounted) {
      _setEditorState(() => _startFreshShown = show);
    }
  }

  Future<void> _startFresh() async {
    if (_existing != null || _saving || _initializing) return;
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
            key: const ValueKey('installments-editor-draft-discard'),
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
    await _draft.clear();
    if (!mounted) return;
    final todayKey = instalmentDayKey(_today);
    _setEditorState(() {
      for (final row in _rows) {
        row.dispose();
      }
      _rows.clear();
      _rowKeys.clear();
      _title.clear();
      _total.clear();
      _order.clear();
      _seller.clear();
      _note.clear();
      _receipt.clear();
      _down.clear();
      _firstDue.text = todayKey;
      _purchaseDate.text = todayKey;
      _provider = 'digipay';
      _providerName = '';
      _providerCustomId = '';
      _unit = _defaultUnit;
      _mode = 'monthly';
      _countValue = 4;
      _downOutside = false;
      _firstPaid = false;
      _rowsTouched = false;
      _schedulePending = false;
      _remind = false;
      _remindDeadline = false;
      _privateAlert = false;
      _days = {0, 2};
      _error = null;
      _invalidRowId = null;
      _detailsOpen = false;
      _restoredDraft = false;
      _startFreshShown = false;
      _recordId = widget.store.newId();
    });
    _draft.resume(markCurrentAsClean: true);
    nexShowBanner(context, message: s(context, 'draftCleared'));
  }

  Widget _draftBanner(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return NexPanel(
      key: const ValueKey('installments-draft-banner'),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.edit_note_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s(context, 'draftRestored'),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: NexSpacing.xs),
                      Text(
                        s(context, 'draftRestoredHint'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('installments-start-fresh'),
                onPressed: _saving ? null : () => unawaited(_startFresh()),
                icon: const Icon(Icons.restart_alt),
                label: Text(s(context, 'startFresh')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
