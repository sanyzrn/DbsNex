part of 'notebook_screen.dart';

/// The invoice of an order, out of the app: as one text — who it is for,
/// what it holds and what is still owed — in the language and on the
/// calendar the person is reading, and with the amounts only when the
/// screen is showing them. Made from what was saved, the same as the
/// summary: an invoice is a copy of the record, never a preview of the
/// save.
extension _NotebookEditorInvoice on _NotebookEditorState {
  String _invoiceText(BuildContext context) {
    final (:body, :unsaved) = _exportState();
    return notebookInvoiceText(
      widget.template,
      body,
      persian: NexModuleStrings.persian(context),
      solar: NexModuleCalendar.solarOf(context),
      maskAmounts: notebookAmountsHidden(context),
      unsaved: unsaved,
    );
  }

  Future<void> _shareInvoice() async {
    final text = _invoiceText(context);
    try {
      await nexModuleShareText(text);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'invoiceShareFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }
}

/// The rows field a quick action appends to: the payments of an order when
/// there is one to log against, and the costs the record's own template
/// keeps — the parts of a repair, the expenses of a project. Both are rows
/// with an amount, which is what a quick action needs to know; the label,
/// the columns and the validation stay the template's own, so a logged row
/// is a row the form itself would have written.
NotebookField? _notebookQuickLogField(
  List<NotebookField> fields,
  List<String> keys,
) {
  for (final key in keys) {
    final field = fields
        .where(
          (field) =>
              field.key == key &&
              field.input == NotebookInput.rows &&
              field.columns.any((column) => column.key == 'amountRial'),
        )
        .firstOrNull;
    if (field != null) return field;
  }
  return null;
}

extension _NotebookEditorQuickLog on _NotebookEditorState {
  /// The payments table of this form, when the template keeps one.
  NotebookField? get _paymentField =>
      _notebookQuickLogField(_fields, const ['payments']);

  /// The costs table of this form, when the template keeps one.
  NotebookField? get _costField =>
      _notebookQuickLogField(_fields, const ['parts', 'costs']);

  /// One quick row, appended to the field's own rows (2.9.18): the date the
  /// calendar opens on is today, the amount is required because a row
  /// without one is the incomplete payment the settlement card already
  /// complains about, and nothing is written until the sheet says so. The
  /// row lands in the form exactly as if it had been typed there — the
  /// same encoding, the same validation, the same draft.
  Future<void> _quickLog(NotebookField field, String titleKey) async {
    final row = await nexShowSheet<Map<String, Object?>>(
      context: context,
      builder: (context) => _NotebookQuickLogSheet(
        field: field,
        title: notebookScreenStrings(context, titleKey),
      ),
    );
    if (row == null || !mounted) return;
    _applyFormChange(() {
      final rows = notebookRows(_values[field.key] ?? _seed[field.key]);
      _values[field.key] = [...rows, row];
      _rowsRevision++;
      _details = true;
      _draft.changed();
    });
  }

  Future<void> _logPayment() => _quickLog(_paymentField!, 'logPayment');

  Future<void> _logCost() => _quickLog(_costField!, 'logCost');
}

/// The sheet a quick log opens: one field a column, the template's own
/// labels, today's date where a payment was made today. Saves only a whole
/// non-negative amount and a day the calendar accepts — the same rules the
/// form's own fields run, because the row it returns is a row of the form.
class _NotebookQuickLogSheet extends StatefulWidget {
  const _NotebookQuickLogSheet({required this.field, required this.title});

  final NotebookField field;
  final String title;

  @override
  State<_NotebookQuickLogSheet> createState() => _NotebookQuickLogSheetState();
}

class _NotebookQuickLogSheetState extends State<_NotebookQuickLogSheet> {
  final _controllers = <String, TextEditingController>{};
  final _issues = <String, NotebookWords>{};

  @override
  void initState() {
    super.initState();
    for (final column in widget.field.columns) {
      final text = column.input == NotebookInput.date
          ? notebookDateText(DateTime.now())
          : '';
      _controllers[column.key] = column.input == NotebookInput.money
          ? NexMoneyController(text: text)
          : TextEditingController(text: text);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final row = {
      for (final column in widget.field.columns)
        column.key: _controllers[column.key]?.text,
    };
    final issues = <String, NotebookWords>{};
    for (final column in widget.field.columns) {
      final error = validateNotebookField(column, row[column.key]);
      if (error != null) issues[column.key] = error;
    }
    if (issues.isNotEmpty) {
      setState(() {
        _issues
          ..clear()
          ..addAll(issues);
      });
      return;
    }
    Navigator.of(context).pop({
      for (final entry in row.entries)
        if (notebookText(entry.value).isNotEmpty) entry.key: entry.value,
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final column in widget.field.columns)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: NexSpacing.md,
                        ),
                        child: _field(column),
                      ),
                  ],
                ),
              ),
            ),
            if (_issues.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: NexSpacing.xs,
                ),
                child: _Notice(
                  key: const ValueKey('notebook-quick-log-invalid'),
                  message: _issueLine(context),
                ),
              ),
            Row(
              children: [
                TextButton(
                  key: const ValueKey('notebook-quick-log-cancel'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(words(context, 'cancel2')),
                ),
                const Spacer(),
                FilledButton.icon(
                  key: const ValueKey('notebook-quick-log-save'),
                  onPressed: _save,
                  icon: const Icon(Icons.check),
                  label: Text(words(context, 'save')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _issueLine(BuildContext context) {
    final words = notebookScreenStrings;
    final entry = _issues.entries.first;
    final column = widget.field.columns
        .where((column) => column.key == entry.key)
        .firstOrNull;
    final message = entry.value.inContext(context);
    final line = column == null
        ? message
        : '${column.label.inContext(context)}: $message';
    return _issues.length > 1
        ? '$line · ${words(context, 'fixIssues', {'n': _issues.length})}'
        : line;
  }

  Widget _field(NotebookField column) {
    final label = column.label.inContext(context);
    final error = _issues[column.key]?.inContext(context);
    final controller = _controllers[column.key]!;
    final ime = notebookTextInputPolicy(column);
    final box = NexTextField(
      key: ValueKey('notebook-quick-log-${column.key}'),
      controller: controller,
      decoration: InputDecoration(
        labelText: column.required ? '$label *' : label,
        errorText: error,
        errorMaxLines: 3,
        suffixText: column.input == NotebookInput.money
            ? (NexModuleStrings.persian(context) ? 'ریال' : 'IRR')
            : null,
      ),
      textDirection:
          column.input == NotebookInput.money ||
              column.input == NotebookInput.date
          ? TextDirection.ltr
          : null,
      autocorrect: ime.autocorrect,
      enableSuggestions: ime.enableSuggestions,
      enableIMEPersonalizedLearning: ime.enableIMEPersonalizedLearning,
      keyboardType: switch (column.input) {
        NotebookInput.money => TextInputType.number,
        NotebookInput.date => TextInputType.datetime,
        _ => TextInputType.text,
      },
    );
    if (column.input == NotebookInput.date) {
      return NexModuleDateEntry(
        controller: controller,
        hyphenated: true,
        child: box,
      );
    }
    return box;
  }
}
