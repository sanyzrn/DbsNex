part of 'notebook_screen.dart';

/// The record out of the app: as one text — its own title, then every visible
/// field it holds, in the language and on the calendar the person is reading.
/// When the form currently shows unsaved edits, the export reflects what the
/// person is looking at and labels it clearly as an unsaved draft, while
/// keeping hidden fields out and masked amounts masked.
extension _NotebookEditorSummary on _NotebookEditorState {
  /// The visible form values encoded into a record body, plus whether they
  /// differ from the saved [_seed].
  ({Map<String, Object?> body, bool unsaved}) _exportState() {
    final encoded = widget.template.encode(
      widget.sharedClients ? ({..._seed}..remove('person')) : _seed,
      _raw,
    );
    final unsaved = _hasVisibleEdits(encoded);
    if (!unsaved) return (body: _seed, unsaved: false);
    // Keep only visible, non-hidden fields for the unsaved export, and never
    // expose raw unparsed money text when amounts are masked.
    final visible = <String, Object?>{};
    for (final field in widget.template.fields) {
      if (field.hidden || !widget.template.shows(field, encoded)) continue;
      if (encoded.containsKey(field.key)) {
        visible[field.key] = encoded[field.key];
      } else if (field.input == NotebookInput.money &&
          notebookText(_raw[field.key]).isNotEmpty) {
        // Carry non-empty unparseable money text only as a signal so masked
        // exports still mask it and never leak raw input.
        visible[field.key] = _raw[field.key];
      }
    }
    return (body: visible, unsaved: true);
  }

  bool _hasVisibleEdits(Map<String, Object?> encoded) {
    if (widget.record == null) return true;
    for (final field in widget.template.fields) {
      if (field.hidden) continue;
      if (!widget.template.shows(field, encoded) &&
          !widget.template.shows(field, _seed)) {
        continue;
      }
      final before = _normalizeForCompare(field, _seed[field.key]);
      final after = _normalizeForCompare(field, encoded[field.key]);
      if (!_sameExportValue(before, after)) return true;
      // Also detect typed text that failed normalization (e.g. a partial date
      // or number currently visible in a field).
      final rawText = notebookText(_raw[field.key]);
      if (rawText.isNotEmpty &&
          after == null &&
          (field.input == NotebookInput.date ||
              field.input == NotebookInput.money ||
              field.input == NotebookInput.count)) {
        return true;
      }
    }
    return false;
  }

  Object? _normalizeForCompare(NotebookField field, Object? value) =>
      switch (field.input) {
        NotebookInput.person =>
          notebookText(value).isEmpty ? null : notebookText(value),
        NotebookInput.date =>
          notebookDay(value) == null
              ? null
              : notebookDateText(notebookDay(value)!),
        NotebookInput.money || NotebookInput.count => notebookWholeRial(
          notebookText(value),
          money: field.input == NotebookInput.money,
        ),
        NotebookInput.checks =>
          value is List && value.isNotEmpty ? [...value] : null,
        NotebookInput.rows => [
          for (final row in notebookRows(value))
            if (notebookHasRow(row, field.columns))
              {
                for (final col in field.columns)
                  col.key: ?_normalizeForCompare(col, row[col.key]),
              },
        ],
        _ => notebookText(value).isEmpty ? null : notebookText(value),
      };

  bool _sameExportValue(Object? a, Object? b) {
    if (a == b) return true;
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_sameExportValue(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final entry in a.entries) {
        if (!b.containsKey(entry.key) ||
            !_sameExportValue(entry.value, b[entry.key])) {
          return false;
        }
      }
      return true;
    }
    return false;
  }

  ({String text, bool unsaved}) _summaryExport(BuildContext context) {
    final (:body, :unsaved) = _exportState();
    return (
      text: notebookSummaryText(
        widget.template,
        body,
        persian: NexModuleStrings.persian(context),
        solar: NexModuleCalendar.solarOf(context),
        maskAmounts: notebookAmountsHidden(context),
        unsaved: unsaved,
      ),
      unsaved: unsaved,
    );
  }

  Future<void> _copySummary() async {
    final (:text, :unsaved) = _summaryExport(context);
    await nexModuleCopyText(text);
    if (mounted) {
      nexShowBanner(
        context,
        message: notebookScreenStrings(
          context,
          unsaved ? 'summaryCopiedUnsaved' : 'summaryCopied',
        ),
      );
    }
  }

  Future<void> _shareSummary() async {
    final (:text, unsaved: _) = _summaryExport(context);
    try {
      await nexModuleShareText(text);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'summaryShareFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }
}
