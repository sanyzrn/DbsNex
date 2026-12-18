part of 'notebook_screen.dart';

extension _NotebookEditorPresentation on _NotebookEditorState {
  NotebookField? get _moneyField =>
      const ['payments', 'depositRial', 'totalRial']
          .map((key) => _fields.where((field) => field.key == key).firstOrNull)
          .nonNulls
          .firstOrNull;

  // Wait for the details panel to finish growing before measuring the target.
  void _scrollToPaymentsAfterOpening(Duration opening) {
    Future.delayed(opening + const Duration(milliseconds: 60), () {
      if (!mounted || !_details || _busy) return;
      final target = _anchors[_moneyField?.key]?.currentContext;
      if (target == null || !target.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: NexMotion.of(target, NexMotion.standard),
          curve: NexMotion.curve,
        ),
      );
    });
  }

  /// The words of the screen, so a record that exists never reads as a form
  /// for one that does not. Every family says it in its own word — «ویرایش
  /// مراجعه» against «مراجعهٔ تازه», «ویرایش کتاب» against «کتاب تازه» — and
  /// a booking keeps the words of a booking.
  String _title(BuildContext context) {
    final words = notebookScreenStrings;
    if (widget.booking) return words(context, 'bookAppointment');
    final noun = widget.template.noun;
    return widget.record != null
        ? noun.editing.inContext(context)
        : noun.fresh.inContext(context);
  }

  /// The button says what saving will do: create one, or change the one on
  /// screen. «ذخیره» alone left both to the imagination.
  String _saveLabel(BuildContext context) {
    final words = notebookScreenStrings;
    if (widget.booking) return words(context, 'bookAppointment');
    final noun = widget.template.noun;
    return widget.record != null
        ? noun.update.inContext(context)
        : noun.create.inContext(context);
  }

  /// The first problem in the words of its field — «Phone: Required» —
  /// because a bare «Required» does not say where.
  String _issueLine(BuildContext context) {
    final words = notebookScreenStrings;
    final entry = _issues.entries.first;
    final top = entry.key.split('.').first;
    final field = _fields.where((field) => field.key == top).firstOrNull;
    final message = entry.value.inContext(context);
    final line = field == null
        ? message
        : '${field.label.inContext(context)}: $message';
    return _issues.length > 1
        ? '$line · ${words(context, 'fixIssues', {'n': _issues.length})}'
        : line;
  }

  /// Who this form is about, before the first field: the notebook the record
  /// belongs to, and — for one that exists — the day and the state it is
  /// stored with. Reopening a journal entry must not read like starting a new
  /// one, and an archived page says so before it is edited again.
  Widget _recordHead(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    final template = widget.template;
    final day = notebookDay(_seed[template.dateKey]);
    final status = template.status?.options
        .where((option) => option.key == _seed[template.statusKey])
        .firstOrNull;
    final archived = _seed['archived'] == true;
    final muted = theme.colorScheme.onSurfaceVariant;
    final bookName = widget.store.notebookBookName;
    final templateName = template.label.inContext(context);
    final meta = [
      if (bookName != null && bookName != templateName) templateName,
      if (day != null) nexModuleDateLabel(context, day),
      if (status != null) status.label.inContext(context),
    ].join(' · ');
    return Padding(
      key: const ValueKey('notebook-record-head'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bookName ?? templateName, style: theme.textTheme.titleSmall),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              meta,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          // An order with amounts tells its money story here, live from the
          // form: the numbers follow every keystroke, so the card can never
          // be a stale copy of the last save. The static recap stays for the
          // families whose story is not the form's own numbers. A record on
          // a rhythm of its own (2.9.19) tells its maintenance story here
          // instead — next due, history, and the one-tap completion — which
          // is the form's own values too, for the same reason.
          if (template.orderAmounts)
            ListenableBuilder(
              listenable: Listenable.merge(_controllers.values.toList()),
              builder: (context, _) => _NotebookOrderSettlement(
                body: _raw,
                onEditPayments: _moneyField == null ? null : _revealPayments,
                // The quick logs (2.9.18): a payment or a cost written
                // through the form's own rows, from the card that states
                // the numbers it changes.
                onLogPayment: _paymentField == null ? null : _logPayment,
                onLogCost: _costField == null ? null : _logCost,
              ),
            )
          else if (template.rhythm != null)
            ListenableBuilder(
              listenable: Listenable.merge(_controllers.values.toList()),
              builder: (context, _) => _NotebookRhythmCard(
                template: template,
                body: _raw,
                onDone: _busy ? null : _rhythmDone,
              ),
            )
          else
            _NotebookRecap(
              family: notebookFamilyOf(widget.store.notebookFamilyModule),
              template: template,
              seed: _seed,
              record: widget.record,
              siblings: widget.siblings,
              clients: widget.clients,
            ),
          if (archived) ...[
            const SizedBox(height: NexSpacing.sm),
            Container(
              key: const ValueKey('notebook-archived-note'),
              padding: const EdgeInsetsDirectional.all(NexSpacing.sm),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.lg),
              ),
              child: Row(
                children: [
                  Icon(Icons.archive_outlined, size: 18, color: muted),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      words(context, 'archiveNotice'),
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
