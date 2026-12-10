part of 'module_notebooks.dart';

typedef NotebookTextInputPolicy = ({
  bool enableSuggestions,
  bool autocorrect,
  bool enableIMEPersonalizedLearning,
});

const _notebookStructuredTextKeys = <String>{
  'brandCode',
  'ratio',
  'ink',
  'colorCode',
  'pigment',
  'contact',
  'serviceContact',
  'assetId',
  'checkoutRef',
  'number',
  'file',
  'grade',
  'weight',
  'distance',
};

/// Suggestion, autocorrect, and keyboard-learning policy for a Notebook field.
///
/// Ordinary prose, titles, and names restore keyboard word suggestions while
/// keeping autocorrect and personalized IME learning independent and disabled;
/// numeric, date/time, reference/photo, and structured code/ID/contact fields
/// leave all three disabled.
NotebookTextInputPolicy notebookTextInputPolicy(NotebookField field) {
  final ordinary =
      (field.input == NotebookInput.text ||
          field.input == NotebookInput.notes ||
          field.input == NotebookInput.person) &&
      !_notebookStructuredTextKeys.contains(field.key);
  return (
    enableSuggestions: ordinary,
    autocorrect: false,
    enableIMEPersonalizedLearning: false,
  );
}
