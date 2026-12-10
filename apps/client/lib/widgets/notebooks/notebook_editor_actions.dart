part of 'notebook_screen.dart';

/// The record out of the app: as one text — its own title, then every field
/// it holds, in the language and on the calendar the person is reading.
/// Made from what was saved, not from the form as it is being edited: a
/// summary is a copy of the record, not a preview of the save, and the
/// amounts only when the screen is showing them.
extension _NotebookEditorSummary on _NotebookEditorState {
  /// The record as one text — its own title, then every field it holds, in
  /// the language and on the calendar the person is reading. Made from what
  /// was saved, not from the form as it is being edited: a summary is a copy
  /// of the record, not a preview of the save.
  String _summaryText(BuildContext context) => notebookSummaryText(
    widget.template,
    _seed,
    persian: NexModuleStrings.persian(context),
    solar: NexModuleCalendar.solarOf(context),
    maskAmounts: notebookAmountsHidden(context),
  );

  Future<void> _copySummary() async {
    final text = _summaryText(context);
    await nexModuleCopyText(text);
    if (mounted) {
      nexShowBanner(
        context,
        message: notebookScreenStrings(context, 'summaryCopied'),
      );
    }
  }

  Future<void> _shareSummary() async {
    final text = _summaryText(context);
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
